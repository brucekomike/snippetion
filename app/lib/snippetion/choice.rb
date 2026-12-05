module Snippetion
  module Choice
    ALPHABET = "0123456789abcdefghijklmnopqrstuvwxyz".freeze
    INDEX = ALPHABET.chars.each_with_index.to_h.freeze

    module_function

    def decode(value)
      normalized = value.to_s.downcase
      raise InvalidChoice, "choice cannot be empty" if normalized.empty?

      normalized.each_char.reduce(0) do |total, char|
        digit = INDEX[char]
        raise InvalidChoice, "invalid choice character: #{char}" unless digit

        (total * ALPHABET.length) + digit
      end
    end

    def encode(value)
      int = Integer(value)
      raise InvalidChoice, "choice cannot be negative" if int.negative?

      int.to_s(36)
    end
  end
end
