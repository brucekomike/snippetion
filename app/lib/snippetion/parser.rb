module Snippetion
  Part = Struct.new(:name, :required, :label, :body, keyword_init: true)

  module Parser
    PART_HEADER = /\A(`{3,})\s*([^\s`]+)\s+(must|opt)(?:\s+(.+?))?\s*\z/.freeze

    module_function

    def parse(source)
      parts = []
      current = nil
      fence_len = 0
      current_body = []

      source.to_s.gsub(/\r\n?/, "\n").each_line do |line|
        chomped = line.chomp
        if current.nil?
          header = PART_HEADER.match(chomped)
          next unless header

          fence_len = header[1].length
          raw_alias = header[4].to_s.strip
          raw_alias = raw_alias[1..-2] if raw_alias.length >= 2 && raw_alias.start_with?('"') && raw_alias.end_with?('"')
          current = {
            name: header[2],
            required: header[3] == "must",
            label: raw_alias.empty? ? header[2] : raw_alias
          }
          current_body = []
          next
        end

        if chomped.match?(/\A`{#{fence_len}}\s*\z/)
          parts << Part.new(
            name: current[:name],
            required: current[:required],
            label: current[:label],
            body: current_body.join
          )
          current = nil
          fence_len = 0
          current_body = []
        else
          current_body << line
        end
      end

      raise ParseError, "unterminated snippet part" if current
      raise ParseError, "snippet must define at least one part" if parts.empty?

      parts
    end

    def render(source, choice)
      render_parts(parse(source), choice)
    end

    def render_parts(parts, choice)
      selected_value = Choice.decode(choice)
      optional_index = 0

      rendered = parts.filter_map do |part|
        next part.body if part.required

        body = part.body if ((selected_value >> optional_index) & 1) == 1
        optional_index += 1
        body
      end

      return "" if rendered.empty?

      rendered.map { |body| body.sub(/\n\z/, "") }.join("\n") + "\n"
    end
  end
end
