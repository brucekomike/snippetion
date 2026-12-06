class SnippetsController < ApplicationController
  before_action :enforce_legacy_access_token!
  before_action :require_login!, only: %i[new create edit update destroy live_preview]
  before_action :set_snippet, only: %i[edit update destroy]
  before_action :authorize_edit!, only: %i[edit update destroy]

  def index
    @query = params[:q].to_s.strip
    @snippets = Snippet.visible_to(current_user).order(:slug)
    if @query.present?
      pattern = "%#{ActiveRecord::Base.sanitize_sql_like(@query)}%"
      @snippets = @snippets.where("slug LIKE ? OR title LIKE ? OR group_name LIKE ? OR project_name LIKE ?", pattern, pattern, pattern, pattern)
    end
    @token_query = current_token_query
  end

  def preview
    @snippet = if params[:slug].present?
      Snippet.find_by!(slug: params[:slug].to_s.downcase)
    else
      Snippet.find_by!(group_name: params[:group].to_s.downcase, project_name: params[:project].to_s.downcase)
    end

    if @snippet.private? && !@snippet.viewable_by?(current_user) && !legacy_access_token_valid?
      if current_user
        render plain: "forbidden\n", status: :forbidden
      else
        redirect_to login_path, alert: "Sign in to view this private snippet."
      end
      return
    end

    @choice = params[:choice].presence || "0"
    @choice_bits = Snippetion::Choice.decode(@choice)
    @parts = @snippet.parsed_parts
    @rendered = @snippet.render(@choice)
    @token_query = current_token_query
    @one_time_totp = (@snippet.private? && (current_user || legacy_access_token_valid?)) ? ServerTotp.current_code : nil
    assign_viewer_navigation(@snippet)
  rescue Snippetion::InvalidChoice => e
    render plain: "#{e.message}\n", status: :bad_request
  rescue Snippetion::ParseError => e
    render plain: "#{e.message}\n", status: :unprocessable_entity
  rescue ActiveRecord::RecordNotFound
    render plain: "not found\n", status: :not_found
  end

  def live_preview
    source = params[:source].to_s
    choice = params[:choice].presence || "0"
    parts = Snippetion::Parser.parse(source)
    rendered = Snippetion::Parser.render_parts(parts, choice)
    optional_parts = parts.reject(&:required).each_with_index.map do |part, idx|
      { index: idx, name: part.name, label: part.label }
    end
    all_parts = parts.map do |part|
      { name: part.name, required: part.required, label: part.label, body: part.body.sub(/\n\z/, "") }
    end

    render json: {
      rendered: rendered,
      optional_parts: optional_parts,
      parts: all_parts
    }
  rescue Snippetion::Error => e
    render json: { error: e.message }, status: :unprocessable_entity
  end

  def new
    @snippet = Snippet.new(
      source: <<~SNIPPET
        ```header must
        #!/bin/bash
        ```

        ```example opt Example optional step
        echo "hello"
        ```
      SNIPPET
    )
    @token_query = current_token_query
  end

  def create
    @snippet = Snippet.new(snippet_params)
    @snippet.user = current_user if current_user
    @token_query = current_token_query
    if @snippet.save
      redirect_to helpers.snippet_viewer_path(@snippet, token: params[:token].presence), notice: "Snippet created."
    else
      render :new, status: :unprocessable_entity
    end
  end

  def edit
    @token_query = current_token_query
    @choice = params[:choice].presence || "0"
    @choice_bits = Snippetion::Choice.decode(@choice)
  rescue Snippetion::InvalidChoice
    @choice = "0"
    @choice_bits = 0
  end

  def update
    @token_query = current_token_query
    if @snippet.update(snippet_params)
      redirect_to helpers.snippet_viewer_path(@snippet, token: params[:token].presence), notice: "Snippet saved."
    else
      @choice = "0"
      @choice_bits = 0
      render :edit, status: :unprocessable_entity
    end
  end

  def destroy
    @snippet.destroy
    redirect_to root_path(token: params[:token].presence), notice: "Snippet deleted."
  end

  private

  def enforce_legacy_access_token!
    return if ENV["ACCESS_TOKEN"].to_s.blank?
    return if current_user || legacy_access_token_valid?

    response.set_header("WWW-Authenticate", 'Bearer realm="snippetion"')
    render plain: "unauthorized\n", status: :unauthorized
  end

  def authorize_edit!
    return if legacy_access_token_valid?
    return if @snippet.editable_by?(current_user)

    render plain: "forbidden\n", status: :forbidden
  end

  def set_snippet
    @snippet = if params[:slug].present?
      Snippet.find_by!(slug: params[:slug].to_s.downcase)
    elsif params[:group].present? && params[:project].present?
      Snippet.find_by!(group_name: params[:group].to_s.downcase, project_name: params[:project].to_s.downcase)
    else
      Snippet.find(params[:id])
    end
  rescue ActiveRecord::RecordNotFound
    render plain: "not found\n", status: :not_found
  end

  def snippet_params
    params.require(:snippet).permit(:slug, :title, :group_name, :project_name, :visibility, :source)
  end

  def assign_viewer_navigation(snippet)
    visible = Snippet.visible_to(current_user)
    scope = snippet.group_name.present? ? visible.where(group_name: snippet.group_name) : visible.where(group_name: [nil, ""])
    siblings = scope.order(:slug).to_a
    if siblings.length > 1
      idx = siblings.index { |s| s.id == snippet.id } || 0
      @prev_snippet = siblings[(idx - 1) % siblings.length]
      @next_snippet = siblings[(idx + 1) % siblings.length]
    end

    groups = visible.order(:group_name, :slug).to_a
    grouped = groups.group_by { |s| s.group_name.to_s }
    group_keys = grouped.keys
    if group_keys.length > 1
      g_idx = group_keys.index(snippet.group_name.to_s) || 0
      prev_key = group_keys[(g_idx - 1) % group_keys.length]
      next_key = group_keys[(g_idx + 1) % group_keys.length]
      @prev_group_snippet = grouped[prev_key].first
      @prev_group_label = prev_key.empty? ? "(ungrouped)" : prev_key
      @next_group_snippet = grouped[next_key].first
      @next_group_label = next_key.empty? ? "(ungrouped)" : next_key
    end
  end
end
