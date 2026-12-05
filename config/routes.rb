Rails.application.routes.draw do
  get "up" => "rails/health#show", as: :rails_health_check
  get ".netrc" => "render#netrc"
  get "tui" => "render#tui", as: :tui_script

  root "snippets#index"

  post "preview" => "snippets#live_preview", as: :live_preview
  post "api/snippets" => "api/snippets#upsert", as: :api_upload_snippet
  resources :snippets, only: %i[new create edit update destroy]

  # Short URLs for bootstrapper and viewer/editor
  get "s/:slug/edit" => "snippets#edit", as: :short_edit, constraints: { slug: /[a-z0-9_-]+/ }
  get "s/:slug(/:choice)" => "render#show_short", as: :short_snippet, constraints: { slug: /[a-z0-9_-]+/, choice: /[a-z0-9]+/ }
  get "i/:slug" => "render#interactive_short", as: :interactive_snippet, constraints: { slug: /[a-z0-9_-]+/ }
  get "p/:slug(/:choice)" => "snippets#preview", as: :short_preview, constraints: { slug: /[a-z0-9_-]+/, choice: /[a-z0-9]+/ }

  # Group/name routes: /v/:group/:project(/:choice), /e/:group/:project, /:group/:project(/:choice)
  get "v/:group/:project(/:choice)" => "snippets#preview", as: :group_viewer, constraints: { group: /[a-z0-9_-]+/, project: /[a-z0-9_-]+/, choice: /[a-z0-9]+/ }
  get "e/:group/:project" => "snippets#edit", as: :group_edit, constraints: { group: /[a-z0-9_-]+/, project: /[a-z0-9_-]+/ }
  get "preview/:group/:project(/:choice)" => "snippets#preview", as: :legacy_preview, constraints: { group: /[a-z0-9_-]+/, project: /[a-z0-9_-]+/, choice: /[a-z0-9]+/ }
  get "edit/:group/:project" => "snippets#edit", as: :legacy_edit, constraints: { group: /[a-z0-9_-]+/, project: /[a-z0-9_-]+/ }
  get ":group/:project(/:choice)" => "render#show_legacy", as: :legacy_snippet, constraints: { group: /[a-z0-9_-]+/, project: /[a-z0-9_-]+/, choice: /[a-z0-9]+/ }
end
