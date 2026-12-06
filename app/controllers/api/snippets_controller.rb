module Api
  class SnippetsController < ActionController::Base
    include Authentication

    skip_forgery_protection
    before_action :require_api_auth!

    def upsert
      group = (params[:group] || params[:group_name]).presence&.downcase
      name = (params[:name] || params[:project] || params[:project_name]).presence&.downcase
      slug = params[:slug].presence&.downcase || (group && name ? "#{group}-#{name}" : name)

      source = if params[:file].respond_to?(:read)
        params[:file].read
      elsif params[:source].present?
        params[:source].to_s
      else
        request.raw_post.to_s
      end

      if slug.blank? || source.blank?
        render json: { error: "slug (or group + name) and source/file are required" }, status: :unprocessable_entity
        return
      end

      snippet = if group.present? && name.present?
        Snippet.find_by(group_name: group, project_name: name)
      end
      snippet ||= Snippet.find_by(slug: slug)
      is_new = snippet.nil?

      if snippet && current_user && !snippet.editable_by?(current_user)
        render json: { error: "forbidden" }, status: :forbidden
        return
      end

      snippet ||= Snippet.new(user: current_user)
      snippet.user ||= current_user

      attrs = {
        slug: slug,
        group_name: group,
        project_name: name,
        title: params[:title].presence || snippet.title || (group && name ? "#{group}/#{name}" : slug),
        source: source
      }
      attrs[:visibility] = params[:visibility] if params[:visibility].present?
      snippet.assign_attributes(attrs)

      if snippet.save
        render json: {
          id: snippet.id,
          slug: snippet.slug,
          group_name: snippet.group_name,
          project_name: snippet.project_name,
          visibility: snippet.visibility,
          urls: {
            raw: short_snippet_path(slug: snippet.slug, choice: "0"),
            preview: group && name ? group_viewer_path(group: group, project: name, choice: "0") : short_preview_path(slug: snippet.slug, choice: "0"),
            edit: group && name ? group_edit_path(group: group, project: name) : short_edit_path(slug: snippet.slug)
          }
        }, status: (is_new ? :created : :ok)
      else
        render json: { errors: snippet.errors.full_messages }, status: :unprocessable_entity
      end
    end

    private

    def require_api_auth!
      return if current_user || legacy_access_token_valid?

      response.set_header("WWW-Authenticate", 'Bearer realm="snippetion"')
      render json: { error: "unauthorized" }, status: :unauthorized
    end
  end
end
