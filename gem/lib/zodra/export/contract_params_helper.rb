# frozen_string_literal: true

module Zodra
  module Export
    module ContractParamsHelper
      private

      def map_contract_params(contract)
        contract.actions.values.map do |action|
          params_name = :"#{action.name}_#{contract.name}_params"
          renamed = Definition.new(name: params_name, kind: :object)
          action.params.attributes.each { |key, attr| renamed.attributes[key] = attr }
          map_object(renamed)
        end.join("\n\n")
      end

      def map_contract_responses(contract)
        parts = contract.actions.values.filter_map do |action|
          next unless action.inline_response?

          response_name = :"#{action.name}_#{contract.name}_response"
          renamed = Definition.new(name: response_name, kind: :object)
          action.response_definition.attributes.each { |key, attr| renamed.attributes[key] = attr }
          map_object(renamed)
        end

        parts.join("\n\n")
      end
    end
  end
end
