# frozen_string_literal: true

module Zodra
  module ResponseSerializer
    def self.call(object, definition, key_format: Zodra.configuration.key_format, type_resolver: TypeRegistry.global,
                  context: {}, path: nil)
      path ||= []
      result = {}

      definition.attributes.each do |attr_name, attribute|
        value = resolve_value(object, attr_name, attribute, context)
        serialized_key = attribute.as || transform_key(attr_name, key_format)
        current_path = path + [serialized_key]

        if !attribute.block && value.nil? && !attribute.optional? && !attribute.nullable? && !key_exists?(object, attr_name)
          handle_missing_attribute(object, attr_name, attribute, definition, current_path)
        end

        if attribute.reference?
          referenced = type_resolver.find!(attribute.reference_name)
          result[serialized_key] = if value.nil?
                                     nil
                                   else
                                     call(value, referenced, key_format:, type_resolver:,
                                                             context:, path: current_path)
                                   end
        elsif attribute.array? && attribute.of
          referenced = type_resolver.find(attribute.of)
          result[serialized_key] = serialize_array(value, referenced, key_format:, type_resolver:, context:,
                                                                      path: current_path)
        else
          result[serialized_key] = value
        end
      end

      result
    end

    def self.resolve_value(object, attr_name, attribute, context)
      if attribute.block
        attribute.block.arity.abs <= 1 ? attribute.block.call(object) : attribute.block.call(object, context)
      else
        extract_value(object, attr_name)
      end
    end

    def self.extract_value(object, attr_name)
      if object.respond_to?(attr_name)
        object.public_send(attr_name)
      elsif object.respond_to?(:key?)
        object.key?(attr_name) ? object[attr_name] : object[attr_name.to_s]
      elsif object.respond_to?(:[])
        object[attr_name]
      end
    end

    def self.key_exists?(object, attr_name)
      if object.respond_to?(:key?)
        object.key?(attr_name) || object.key?(attr_name.to_s)
      else
        object.respond_to?(attr_name)
      end
    end

    def self.handle_missing_attribute(object, attr_name, attribute, definition, path)
      hints = detect_hints(object, attr_name)

      error = MissingAttributeError.new(
        attribute_name: attr_name,
        attribute_type: attribute_type_label(attribute),
        definition_name: definition.name,
        path: path || [],
        object_class: object.class,
        available_keys: object.respond_to?(:keys) ? object.keys : nil,
        hints:
      )

      raise error if Zodra.configuration.strict_serialization

      Zodra.configuration.logger.warn(error.message)
    end

    def self.detect_hints(object, attr_name)
      return [] unless object.respond_to?(:keys)

      hints = []
      camel = camel_case(attr_name.to_s)

      hints << "object has camelCase key '#{camel}' — use a block or fix the data source" if object.keys.map(&:to_s).include?(camel)

      hints
    end

    def self.serialize_array(values, element_definition, key_format:, type_resolver:, context: {}, path: [])
      return [] if values.nil?

      if element_definition
        values.each_with_index.map do |element, index|
          element_path = path.empty? ? [] : path[0...-1] + ["#{path.last}[#{index}]"]
          call(element, element_definition, key_format:, type_resolver:, context:, path: element_path)
        end
      else
        Array(values)
      end
    end

    def self.transform_key(key, key_format)
      key_string = key.to_s

      case key_format
      when :camel then camel_case(key_string)
      when :keep then key_string
      else key_string
      end
    end

    def self.camel_case(string)
      parts = string.split('_')
      parts.first + parts[1..].map(&:capitalize).join
    end

    def self.attribute_type_label(attribute)
      if attribute.reference?
        "reference → :#{attribute.reference_name}"
      elsif attribute.array?
        attribute.of ? "array of :#{attribute.of}" : 'array'
      else
        attribute.type.to_s
      end
    end

    private_class_method :resolve_value, :extract_value, :key_exists?, :handle_missing_attribute,
                         :detect_hints, :attribute_type_label, :serialize_array, :transform_key, :camel_case
  end
end
