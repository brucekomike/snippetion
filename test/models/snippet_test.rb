require "test_helper"

class SnippetTest < ActiveSupport::TestCase
  test "validates slug presence, format, and uniqueness" do
    s1 = Snippet.create!(slug: "b1", source: "```a must\necho 1\n```")
    assert s1.persisted?

    dup = Snippet.new(slug: "b1", source: "```a must\necho 1\n```")
    assert_not dup.valid?

    bad = Snippet.new(slug: "bad slug!", source: "```a must\necho 1\n```")
    assert_not bad.valid?
  end

  test "normalizes CRLF line endings on save" do
    s = Snippet.create!(slug: "crlf", source: "```a must\r\nexport B=aaa\r\n```\r\n")
    assert_equal "```a must\nexport B=aaa\n```\n", s.source
  end

  test "validates source syntax on save" do
    s = Snippet.new(slug: "broken", source: "```a must\nunterminated")
    assert_not s.valid?
    assert_includes s.errors[:source].join, "unterminated"
  end
end
