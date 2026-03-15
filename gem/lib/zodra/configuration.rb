# frozen_string_literal: true

require 'logger'

module Zodra
  class Configuration
    DEFAULTS = {
      output_path: 'app/javascript/types',
      key_format: :camel,
      zod_import: 'zod',
      strict_params: true,
      strict_serialization: true,
      logger: Logger.new($stderr),
      openapi_title: nil,
      openapi_version: nil,
      openapi_description: nil
    }.freeze

    attr_accessor :output_path, :key_format, :zod_import, :strict_params, :strict_serialization, :logger,
                  :openapi_title, :openapi_version, :openapi_description

    def initialize
      DEFAULTS.each { |key, value| public_send(:"#{key}=", value) }
    end
  end
end
