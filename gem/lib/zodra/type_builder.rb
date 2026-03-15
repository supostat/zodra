# frozen_string_literal: true

module Zodra
  class TypeBuilder
    PRIMITIVES = %i[string integer decimal boolean datetime date uuid binary number].freeze

    def initialize(definition)
      @definition = definition
    end

    def description(text)
      @definition.description = text
    end

    PRIMITIVES.each do |primitive_type|
      define_method(primitive_type) do |name, **options, &block|
        @definition.add_attribute(name, type: primitive_type, block:, **options)
      end

      define_method(:"#{primitive_type}?") do |name, **options, &block|
        @definition.add_attribute(name, type: primitive_type, optional: true, block:, **options)
      end
    end

    def reference(name, to: nil, **, &block)
      target = to || name
      @definition.add_attribute(name, type: :reference, reference_name: target, block:, **)
    end

    def array(name, of: nil, **, &block)
      @definition.add_attribute(name, type: :array, of:, block:, **)
    end

    def from(type_name, pick: nil, omit: nil, partial: false)
      source = TypeRegistry.global.find!(type_name)
      TypeDeriver.new(source, pick:, omit:, partial:).apply(@definition)
    end

    def timestamps
      datetime :created_at
      datetime :updated_at
    end

    def method_missing(method_name, *args, **, &block)
      name_string = method_name.to_s
      optional = name_string.end_with?('?')
      resolved_name = optional ? name_string.delete_suffix('?').to_sym : method_name

      if ScalarRegistry.global.exists?(resolved_name)
        @definition.add_attribute(args.first, type: resolved_name, optional:, block:, **)
      elsif (enum_def = TypeRegistry.global.find(resolved_name)) && enum_def.kind == :enum
        @definition.add_attribute(args.first, type: :string, enum_type_name: resolved_name, optional:, block:, **)
      else
        super
      end
    end

    def respond_to_missing?(method_name, include_private = false)
      resolved_name = method_name.to_s.delete_suffix('?').to_sym
      ScalarRegistry.global.exists?(resolved_name) || enum_type?(resolved_name) || super
    end

    private

    def enum_type?(name)
      (def_entry = TypeRegistry.global.find(name)) && def_entry.kind == :enum
    end
  end
end
