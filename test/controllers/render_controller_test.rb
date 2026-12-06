require "test_helper"

class RenderControllerTest < ActionDispatch::IntegrationTest
  setup do
    @snippet = Snippet.create!(
      slug: "b1",
      group_name: "bash",
      project_name: "test",
      source: <<~SNIPPET
        ```part1 must
        #!/bin/bash
        ```

        ```part2 opt
        echo A
        ```

        ```part3 opt
        export B=aaa
        ```

        ```part5 must
        echo $B
        ```
      SNIPPET
    )
  end

  test "serves short route /s/:slug/:choice" do
    get "/s/b1/3"
    assert_response :success
    assert_equal "text/plain; charset=utf-8", response.content_type
    assert_equal "#!/bin/bash\necho A\nexport B=aaa\necho $B\n", response.body
  end

  test "defaults choice to 0 on short and legacy routes" do
    get "/s/b1"
    assert_response :success
    assert_equal "#!/bin/bash\necho $B\n", response.body

    get "/bash/test"
    assert_response :success
    assert_equal "#!/bin/bash\necho $B\n", response.body
  end

  test "serves legacy /:group/:project/:choice route" do
    get "/bash/test/2"
    assert_response :success
    assert_equal "#!/bin/bash\nexport B=aaa\necho $B\n", response.body
  end

  test "serves interactive dialog script on /i/:slug" do
    get "/i/b1"
    assert_response :success
    assert_equal "text/plain; charset=utf-8", response.content_type
    assert_includes response.body, "dialog --separate-output --checklist"
    assert_includes response.body, "echo A"
    assert_includes response.body, "export B=aaa"
  end

  test "serves full pure-bash dialog TUI on /tui" do
    get "/tui"
    assert_response :success
    assert_equal "text/plain; charset=utf-8", response.content_type
    assert_includes response.body, "Select a group:"
    assert_includes response.body, "pick_snippet_in_group"
    assert_includes response.body, "--separate-output --checklist"
    assert_includes response.body, '--no-label "Back" --yesno'
  end

  test "returns 404 for unknown slug or invalid route choice" do
    get "/s/missing/0"
    assert_response :not_found

    get "/bash/test/-"
    assert_response :not_found
  end

  test "enforces ACCESS_TOKEN with query param or bearer header" do
    with_env("ACCESS_TOKEN" => "preview-token") do
      get "/s/b1/3"
      assert_response :unauthorized
      assert_equal 'Bearer realm="snippetion"', response.headers["WWW-Authenticate"]

      get "/s/b1/3", params: { token: "preview-token" }
      assert_response :success

      get "/s/b1/2", headers: { "Authorization" => "Bearer preview-token" }
      assert_response :success
      assert_equal "#!/bin/bash\nexport B=aaa\necho $B\n", response.body
    end
  end

  test "serves .netrc entry when ACCESS_TOKEN is configured" do
    get "/.netrc"
    assert_response :success
    assert_includes response.body, "# No ACCESS_TOKEN"

    with_env("ACCESS_TOKEN" => "preview-token") do
      get "/.netrc", params: { token: "wrong" }
      assert_response :unauthorized

      get "/.netrc", params: { token: "preview-token", host: "example.com", login: "myuser" }
      assert_response :success
      assert_equal "machine example.com\nlogin myuser\npassword preview-token\n", response.body

      get "/.netrc", params: { token: "preview-token" }
      assert_response :success
      assert_includes response.body, "machine localhost\n"
      assert_includes response.body, "login token\n"
    end
  end

  test "protects private snippets with login, api_token, or one-time TOTP" do
    owner = User.create!(username: "owner", password: "password123", password_confirmation: "password123")
    owner.setup_totp!
    owner.enable_totp!(ROTP::TOTP.new(owner.totp_secret).now)

    Snippet.create!(slug: "priv", user: owner, visibility: "private", source: "```a must\necho secret\n```")

    get "/s/priv/0"
    assert_response :unauthorized

    get "/s/priv/0", headers: { "Authorization" => "Bearer #{owner.api_token}" }
    assert_response :success
    assert_equal "echo secret\n", response.body

    travel_to 35.seconds.from_now do
      totp_code = ROTP::TOTP.new(owner.totp_secret).now
      get "/s/priv/0?#{totp_code}"
      assert_response :success
      assert_equal "echo secret\n", response.body

      # Same TOTP code cannot be replayed
      get "/s/priv/0?#{totp_code}"
      assert_response :unauthorized
    end
  end

  test "accepts built-in ServerTotp without per-user TOTP setup" do
    ServerTotp.reset_for_test!
    owner = User.create!(username: "nototp", password: "password123", password_confirmation: "password123")
    Snippet.create!(slug: "spriv", user: owner, visibility: "private", source: "```a must\necho server\n```")

    travel_to 35.seconds.from_now do
      code = ServerTotp.current_code
      get "/s/spriv/0?#{code}"
      assert_response :success
      assert_equal "echo server\n", response.body

      get "/s/spriv/0?#{code}"
      assert_response :unauthorized
    end
  end

  private

  def with_env(vars)
    old = vars.keys.index_with { |k| ENV[k] }
    vars.each { |k, v| ENV[k] = v }
    yield
  ensure
    old.each { |k, v| ENV[k] = v }
  end
end
