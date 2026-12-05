module ApplicationHelper
  def snippet_viewer_path(snippet, choice: "0", token: nil)
    if snippet.group_name.present? && snippet.project_name.present?
      group_viewer_path(group: snippet.group_name, project: snippet.project_name, choice: choice, token: token.presence)
    else
      short_preview_path(slug: snippet.slug, choice: choice, token: token.presence)
    end
  end

  def snippet_editor_path(snippet, token: nil)
    if snippet.group_name.present? && snippet.project_name.present?
      group_edit_path(group: snippet.group_name, project: snippet.project_name, token: token.presence)
    else
      short_edit_path(slug: snippet.slug, token: token.presence)
    end
  end
end
