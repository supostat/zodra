# frozen_string_literal: true

module Zodra
  module KeyTransform
    def self.camel_case(string)
      parts = string.to_s.split('_')
      parts.first + parts[1..].map(&:capitalize).join
    end

    def self.pascal_case(string)
      string.to_s.split('_').map(&:capitalize).join
    end

    def self.file_name(string)
      string.to_s.tr('_', '-')
    end

    def self.transform(key, format:)
      key_string = key.to_s
      case format
      when :camel then camel_case(key_string)
      when :pascal then pascal_case(key_string)
      else key_string
      end
    end
  end
end
