require "test_helper"

module Api
  class SnippetsControllerTest < ActionDispatch::IntegrationTest
    setup do
      @user = User.create!(username: "alice", password: "password123", password_confirmation: "password123")
    end

    test "requires user api_token and uploads snippet via JSON" do
      post "/api/snippets", params: {
        group: "linux",
        name: "bootstrap",
        source: "```init must\n#!/bin/sh\necho ok\n```"
      }, as: :json
      assert_response :unauthorized

      post "/api/snippets",
        params: {
          group: "linux",
          name: "bootstrap",
          visibility: "private",
          source: "```init must\n#!/bin/sh\necho ok\n```"
        },
        headers: { "Authorization" => "Bearer #{@user.api_token}" },
        as: :json

      assert_response :created
      json = JSON.parse(response.body)
      assert_equal "linux-bootstrap", json["slug"]
      assert_equal "private", json["visibility"]
      assert_equal "/v/linux/bootstrap/0", json.dig("urls", "preview")
      assert_equal "/e/linux/bootstrap", json.dig("urls", "edit")

      snippet = Snippet.find_by!(slug: "linux-bootstrap")
      assert_equal @user.id, snippet.user_id
    end

    test "forbids overwriting another user's snippet" do
      other = User.create!(username: "bob", password: "password123", password_confirmation: "password123")
      Snippet.create!(slug: "linux-owned", group_name: "linux", project_name: "owned", user: other, source: "```a must\necho 1\n```")

      post "/api/snippets",
        params: { group: "linux", name: "owned", source: "```a must\necho 2\n```" },
        headers: { "Authorization" => "Bearer #{@user.api_token}" },
        as: :json
      assert_response :forbidden
    end
  end
end
