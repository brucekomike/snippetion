require "test_helper"

module Api
  class SnippetsControllerTest < ActionDispatch::IntegrationTest
    test "uploads snippet via JSON without auth when ACCESS_TOKEN is unset" do
      post "/api/snippets", params: {
        group: "linux",
        name: "bootstrap",
        source: "```init must\n#!/bin/sh\necho ok\n```"
      }, as: :json

      assert_response :created
      json = JSON.parse(response.body)
      assert_equal "linux-bootstrap", json["slug"]
      assert_equal "/v/linux/bootstrap/0", json.dig("urls", "preview")
      assert_equal "/e/linux/bootstrap", json.dig("urls", "edit")
      assert_equal "#!/bin/sh\necho ok\n", Snippet.find_by!(slug: "linux-bootstrap").render("0")
    end

    test "enforces optional ACCESS_TOKEN on upload when configured" do
      with_env("ACCESS_TOKEN" => "upload-secret") do
        post "/api/snippets", params: {
          group: "linux",
          name: "sec",
          source: "```a must\necho 1\n```"
        }, as: :json
        assert_response :unauthorized

        post "/api/snippets",
          params: { group: "linux", name: "sec", source: "```a must\necho 1\n```" },
          headers: { "Authorization" => "Bearer upload-secret" },
          as: :json
        assert_response :created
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
end
