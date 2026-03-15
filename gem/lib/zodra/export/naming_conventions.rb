# frozen_string_literal: true

module Zodra
  module Export
    module NamingConventions
      private

      def pascal_case(name)
        KeyTransform.pascal_case(name)
      end

      def camel_case(name)
        KeyTransform.camel_case(name)
      end

      def file_name(name)
        KeyTransform.file_name(name)
      end

      def strip_base_path(path, base_path)
        return path unless base_path

        path.delete_prefix(base_path)
      end
    end
  end
end
