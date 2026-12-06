require "test_helper"

class SnippetsControllerTest < ActionDispatch::IntegrationTest
  setup do
    @user = User.create!(username: "alice", password: "password123", password_confirmation: "password123")
    @snippet = Snippet.create!(
      slug: "b1",
      user: @user,
      group_name: "bash",
      project_name: "test",
      title: "Bash Test",
      source: <<~SNIPPET
        ```part1 must
        #!/bin/bash
        ```

        ```part2 opt "Echo A"
        echo A
        ```
      SNIPPET
    )
  end

  test "renders dashboard index as kanban and filters by query" do
    post "/login", params: { username: "alice", password: "password123" }

    get "/"
    assert_response :success
    assert_includes response.body, "kanban-board"
    assert_includes response.body, "/v/bash/test/0"
    assert_includes response.body, "/e/bash/test"
    assert_includes response.body, "quick-copy-tui-btn"
    assert_includes response.body, "api-upload-cmd"
    assert_not_includes response.body, "quick-copy-entry-btn"

    get "/", params: { q: "nonexistent" }
    assert_response :success
    assert_not_includes response.body, "kanban-board"
  end

  test "renders editor at /e/:group/:project without quick exec or toggle selector" do
    post "/login", params: { username: "alice", password: "password123" }

    get "/e/bash/test"
    assert_response :success
    assert_includes response.body, "editor-preview"
    assert_not_includes response.body, "editor-curl-cmd"
    assert_not_includes response.body, "editor-options"
  end

  test "private snippet requires login to view or edit" do
    priv = Snippet.create!(slug: "priv1", user: @user, group_name: "bash", project_name: "priv1", visibility: "private", source: "```a must\necho secret\n```")

    get "/v/bash/priv1/0"
    assert_redirected_to login_path

    get "/e/bash/priv1"
    assert_redirected_to login_path

    other = User.create!(username: "bob", password: "password123", password_confirmation: "password123")
    post "/login", params: { username: "bob", password: "password123" }

    get "/v/bash/priv1/0"
    assert_response :forbidden

    get "/e/bash/priv1"
    assert_response :forbidden

    post "/login", params: { username: "alice", password: "password123" }
    get "/v/bash/priv1/0"
    assert_response :success
    assert_includes response.body, "echo secret"
    assert_match %r{/s/priv1/0\?\d{6}}, response.body
  end

  test "renders viewer on /v/:group/:project/:choice and /p/:slug/:choice" do
    Snippet.create!(slug: "b2", group_name: "bash", project_name: "two", source: "```h must\necho 2\n```")
    Snippet.create!(slug: "py1", group_name: "python", project_name: "one", source: "```h must\nprint(1)\n```")

    get "/v/bash/test/0"
    assert_response :success
    assert_includes response.body, "viewer-layout"
    assert_includes response.body, "opt-panel"
    assert_includes response.body, "is-unselected"
    assert_includes response.body, "Echo A"
    assert_includes response.body, "curl -fsSL"
    assert_includes response.body, "wget -qO-"
    assert_includes response.body, "/i/b1"
    assert_includes response.body, "nav-next-project"
    assert_includes response.body, "nav-next-group"

    get "/p/b1/0"
    assert_response :success

    get "/preview/bash/test/1"
    assert_response :success
    assert_includes response.body, "is-selected"
    assert_includes response.body, "echo A"
  end

  test "live_preview returns rendered output and optional parts JSON" do
    post "/login", params: { username: "alice", password: "password123" }

    post "/preview", params: {
      source: "```h must\n#!/bin/sh\n```\n```o opt \"Docker\"\napk add docker\n```",
      choice: "1"
    }, as: :json

    assert_response :success
    json = JSON.parse(response.body)
    assert_equal "#!/bin/sh\napk add docker\n", json["rendered"]
    assert_equal "Docker", json["optional_parts"].first["label"]
  end

  test "creates, updates, and deletes a snippet" do
    post "/login", params: { username: "alice", password: "password123" }

    post "/snippets", params: {
      snippet: {
        slug: "init2",
        group_name: "bash",
        project_name: "init2",
        title: "Init 2",
        source: "```h must\necho hi\n```"
      }
    }
    created = Snippet.find_by!(slug: "init2")
    assert_redirected_to group_viewer_path(group: "bash", project: "init2", choice: "0")

    patch "/snippets/#{created.id}", params: {
      snippet: { title: "Init 2 Updated" }
    }
    assert_redirected_to group_viewer_path(group: "bash", project: "init2", choice: "0")
    assert_equal "Init 2 Updated", created.reload.title

    delete "/snippets/#{created.id}"
    assert_redirected_to root_path
    assert_nil Snippet.find_by(slug: "init2")
  end
end
