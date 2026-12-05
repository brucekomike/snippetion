require "shellwords"

class RenderController < ActionController::Base
  include TokenAuthenticatable

  skip_before_action :authenticate_with_token!, only: :netrc

  def show_short
    snippet = Snippet.find_by!(slug: params[:slug].to_s.downcase)
    render_snippet(snippet)
  end

  def interactive_short
    snippet = Snippet.find_by!(slug: params[:slug].to_s.downcase)
    render plain: build_dialog_script(snippet)
  rescue Snippetion::ParseError => e
    render plain: "#{e.message}\n", status: :unprocessable_entity
  end

  def tui
    snippets = Snippet.order(:slug).to_a
    render plain: build_tui_script(snippets)
  end

  def show_legacy
    snippet = Snippet.find_by!(
      group_name: params[:group].to_s.downcase,
      project_name: params[:project].to_s.downcase
    )
    render_snippet(snippet)
  end

  def netrc
    expected = configured_access_token
    if expected.blank?
      render plain: "# No ACCESS_TOKEN is configured on this server.\n"
      return
    end

    provided = provided_token
    unless provided.present? && ActiveSupport::SecurityUtils.secure_compare(provided, expected)
      response.set_header("WWW-Authenticate", 'Bearer realm="snippetion"')
      render plain: "unauthorized\n", status: :unauthorized
      return
    end

    host = params[:host].presence || "localhost"
    login = params[:login].presence || "token"
    render plain: "machine #{host}\nlogin #{login}\npassword #{provided}\n"
  end

  private

  def render_snippet(snippet)
    choice = params[:choice].presence || "0"
    render plain: snippet.render(choice)
  rescue Snippetion::InvalidChoice => e
    render plain: "#{e.message}\n", status: :bad_request
  rescue Snippetion::ParseError => e
    render plain: "#{e.message}\n", status: :unprocessable_entity
  rescue ActiveRecord::RecordNotFound
    render plain: "not found\n", status: :not_found
  end

  def build_dialog_script(snippet)
    parts = snippet.parsed_parts
    opt_items = []
    opt_idx = 0

    part_blocks = parts.each_with_index.map do |part, idx|
      delim = "__SNIPPETION_PART_#{idx}__"
      body = part.body.sub(/\n\z/, "")
      if part.required
        "read -r -d '' PART_#{idx} <<'#{delim}' || true\n#{body}\n#{delim}"
      else
        opt_items << [opt_idx, part.label]
        opt_idx += 1
        "read -r -d '' PART_#{idx} <<'#{delim}' || true\n#{body}\n#{delim}"
      end
    end.join("\n\n")

    dialog_args = opt_items.map do |idx, label|
      "#{idx} #{Shellwords.escape(label)} off"
    end.join(" ")

    compose_lines = []
    cur_opt = 0
    parts.each_with_index do |part, idx|
      if part.required
        compose_lines << "OUT+=\"$PART_#{idx}\"$'\\n'"
      else
        compose_lines << "if [[ \" $CHOICES \" == *\" #{cur_opt} \"* ]]; then OUT+=\"$PART_#{idx}\"$'\\n'; fi"
        cur_opt += 1
      end
    end

    <<~BASH
      #!/usr/bin/env bash
      set -euo pipefail

      #{part_blocks}

      CHOICES=""
      if [[ #{opt_items.length} -gt 0 ]]; then
        if ! command -v dialog >/dev/null 2>&1; then
          echo "Error: 'dialog' is required for interactive mode." >&2
          exit 1
        fi
        CHOICES=$(dialog --separate-output --checklist #{Shellwords.escape(snippet.display_title)} 20 72 12 #{dialog_args} 3>&1 1>&2 2>&3) || exit 1
        CHOICES=$(printf '%s' "$CHOICES" | tr '\\n' ' ')
        clear
      fi

      OUT=""
      #{compose_lines.join("\n")}

      bash -s <<< "$OUT"
    BASH
  end

  def build_tui_script(snippets)
    grouped = snippets.group_by { |s| s.group_name.presence || "(ungrouped)" }
    group_names = grouped.keys.sort
    group_menu_args = group_names.map do |g|
      count = grouped[g].length
      "#{Shellwords.escape(g)} #{Shellwords.escape("#{count} script(s)")}"
    end.join(" ")

    group_cases = group_names.map do |g|
      items = grouped[g].map do |s|
        label = s.project_name.presence || s.slug
        "#{Shellwords.escape(s.slug)} #{Shellwords.escape("#{label} — #{s.display_title}")}"
      end.join(" ")

      <<~GCASE
        #{Shellwords.escape(g)})
            SELECTED_SLUG=$(dialog --cancel-label "Back" --menu #{Shellwords.escape("Group: #{g}")} 20 72 12 #{items} 3>&1 1>&2 2>&3) || return 1
            ;;
      GCASE
    end.join("\n")

    snippet_cases = snippets.map do |s|
      parts = s.parsed_parts
      opt_idx = 0
      checklist_items = []
      compose_lines = []

      part_reads = parts.each_with_index.map do |part, idx|
        delim = "__SNIPPETION_#{s.id}_#{idx}__"
        body = part.body.sub(/\n\z/, "")
        if part.required
          compose_lines << "    OUT+=\"$P_#{idx}\"$'\\n'"
        else
          checklist_items << "#{opt_idx} #{Shellwords.escape(part.label)} off"
          compose_lines << "    if [[ \" $CHOICES \" == *\" #{opt_idx} \"* ]]; then OUT+=\"$P_#{idx}\"$'\\n'; fi"
          opt_idx += 1
        end
        "    read -r -d '' P_#{idx} <<'#{delim}' || true\n#{body}\n#{delim}"
      end.join("\n")

      checklist_call = if checklist_items.empty?
        "    CHOICES=\"\""
      else
        "    CHOICES=$(dialog --cancel-label \"Back\" --separate-output --checklist #{Shellwords.escape(s.display_title)} 20 72 12 #{checklist_items.join(' ')} 3>&1 1>&2 2>&3) || return 1\n    CHOICES=$(printf '%s' \"$CHOICES\" | tr '\\n' ' ')"
      end

      <<~CASE
        #{Shellwords.escape(s.slug)})
        #{part_reads}
        #{checklist_call}
            OUT=""
        #{compose_lines.join("\n")}
            ;;
      CASE
    end.join("\n")

    <<~BASH
      #!/usr/bin/env bash
      set -euo pipefail

      if ! command -v dialog >/dev/null 2>&1; then
        echo "Error: 'dialog' is required for TUI mode." >&2
        exit 1
      fi

      if [[ #{snippets.length} -eq 0 ]]; then
        echo "No snippets available." >&2
        exit 1
      fi

      TMP_OUT=$(mktemp)
      trap 'rm -f "$TMP_OUT"' EXIT

      pick_snippet_in_group() {
        local grp="$1"
        case "$grp" in
      #{group_cases}
          *)
            return 1
            ;;
        esac
      }

      select_and_compose() {
        local slug="$1"
        case "$slug" in
      #{snippet_cases}
          *)
            return 1
            ;;
        esac
      }

      while true; do
        SELECTED_GROUP=$(dialog --cancel-label "Exit" --menu "Select a group:" 20 72 12 #{group_menu_args} 3>&1 1>&2 2>&3) || exit 0

        while true; do
          pick_snippet_in_group "$SELECTED_GROUP" || break

          while true; do
            select_and_compose "$SELECTED_SLUG" || break
            printf '%s' "$OUT" > "$TMP_OUT"

            if ! dialog --title "Preview: $SELECTED_SLUG" --yes-label "Run / Print" --no-label "Back" --yesno "$(cat "$TMP_OUT")" 22 76; then
              continue
            fi

            ACTION=$(dialog --cancel-label "Back" --menu "Action for $SELECTED_SLUG:" 14 54 4 \
              1 "Run with bash" \
              2 "Print to stdout" \
              3 "Back to toggles" \
              4 "Back to scripts" \
              3>&1 1>&2 2>&3) || continue

            case "$ACTION" in
              1)
                clear
                bash -s <<< "$OUT"
                exit 0
                ;;
              2)
                clear
                printf '%s' "$OUT"
                exit 0
                ;;
              3)
                continue
                ;;
              4)
                break
                ;;
            esac
          done
        done
      done
    BASH
  end

  rescue_from ActiveRecord::RecordNotFound do
    render plain: "not found\n", status: :not_found
  end
end
