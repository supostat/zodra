# frozen_string_literal: true

module Zodra
  class VariantBuilder
    attr_reader :attributes

    PRIMITIVES = TypeBuilder::PRIMITIVES

    def initialize
      @attributes = {}
    end

    PRIMITIVES.each do |primitive_type|
      define_method(primitive_type) do |name, **options, &block|
        @attributes[name.to_sym] = Attribute.new(name:, type: primitive_type, block:, **options)
      end

      define_method(:"#{primitive_type}?") do |name, **options, &block|
        @attributes[name.to_sym] = Attribute.new(name:, type: primitive_type, optional: true, block:, **options)
      end
    end
  end
end
