require "test_helper"

class SnippetionParserTest < ActiveSupport::TestCase
  SOURCE = <<~SNIPPET
    ```part1 must
    #!/bin/bash
    ```

    ```part2 opt "Print A"
    echo A
    ```

    ```part3 opt
    export B=aaa
    ```

    ```part4 opt
    export D=ggg
    ```

    ```part5 must
    echo $B $D
    ```
  SNIPPET

  test "parses required and optional parts with labels" do
    parts = Snippetion::Parser.parse(SOURCE)
    assert_equal 5, parts.length
    assert_equal %w[part1 part5], parts.select(&:required).map(&:name)
    opt = parts.reject(&:required)
    assert_equal "Print A", opt[0].label
    assert_equal "part3", opt[1].label
  end

  test "renders selected optional parts by base36 choice bits" do
    assert_equal "#!/bin/bash\nexport B=aaa\necho $B $D\n", Snippetion::Parser.render(SOURCE, "2")
    assert_equal "#!/bin/bash\necho A\necho $B $D\n", Snippetion::Parser.render(SOURCE, "1")
    assert_equal "#!/bin/bash\necho A\nexport B=aaa\nexport D=ggg\necho $B $D\n", Snippetion::Parser.render(SOURCE, "7")
    assert_equal "#!/bin/bash\necho A\nexport B=aaa\necho $B $D\n", Snippetion::Parser.render(SOURCE, "z")
  end

  test "supports unquoted multi-word aliases after must or opt" do
    source = <<~SNIPPET
      ```hdr must Header setup script
      #!/bin/sh
      ```
      ```docker opt Install Docker and Compose
      apk add docker
      ```
    SNIPPET

    parts = Snippetion::Parser.parse(source)
    assert_equal "Header setup script", parts[0].label
    assert_equal "Install Docker and Compose", parts[1].label
  end

  test "normalizes CRLF line endings in source" do
    crlf = "```h must\r\n#!/bin/bash\r\n```\r\n```b opt\r\nexport B=aaa\r\n```\r\n"
    assert_equal "#!/bin/bash\nexport B=aaa\n", Snippetion::Parser.render(crlf, "1")
  end

  test "supports nested backticks when outer fence has 4 backticks" do
    nested = <<~SNIPPET
      ````docs must
      ```bash
      echo inside
      ```
      ````
    SNIPPET

    assert_equal "```bash\necho inside\n```\n", Snippetion::Parser.render(nested, "0")
  end

  test "supports arbitrary precision bitmasks beyond 31 bits" do
    parts = (0..35).map { |i| "```p#{i} opt\necho #{i}\n```" }.join("\n")
    choice = Snippetion::Choice.encode(1 << 35)
    assert_equal "echo 35\n", Snippetion::Parser.render(parts, choice)
  end

  test "raises ParseError on unterminated part" do
    assert_raises(Snippetion::ParseError) do
      Snippetion::Parser.parse("```broken must\necho hi\n")
    end
  end

  test "raises InvalidChoice on invalid character" do
    assert_raises(Snippetion::InvalidChoice) do
      Snippetion::Choice.decode("-")
    end
  end
end
