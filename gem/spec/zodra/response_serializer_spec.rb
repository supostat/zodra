# frozen_string_literal: true

require 'ostruct'

RSpec.describe Zodra::ResponseSerializer do
  before { Zodra.configuration.key_format = :keep }

  after do
    Zodra::TypeRegistry.global.clear!
    Zodra.configuration.key_format = :camel
  end

  describe '.call' do
    it 'serializes object with primitive attributes' do
      definition = build_definition(
        name: { type: :string },
        amount: { type: :decimal }
      )
      object = OpenStruct.new(name: 'INV-1', amount: 100)

      result = described_class.call(object, definition)

      expect(result).to eq({ 'name' => 'INV-1', 'amount' => 100 })
    end

    it 'serializes hash with symbol keys' do
      definition = build_definition(name: { type: :string })

      result = described_class.call({ name: 'John' }, definition)

      expect(result).to eq({ 'name' => 'John' })
    end

    it 'serializes hash with string keys' do
      definition = build_definition(name: { type: :string })

      result = described_class.call({ 'name' => 'John' }, definition)

      expect(result).to eq({ 'name' => 'John' })
    end

    it 'applies camelCase key format' do
      definition = build_definition(
        first_name: { type: :string },
        last_name: { type: :string }
      )
      object = OpenStruct.new(first_name: 'John', last_name: 'Doe')

      result = described_class.call(object, definition, key_format: :camel)

      expect(result).to eq({ 'firstName' => 'John', 'lastName' => 'Doe' })
    end

    it 'serializes referenced types' do
      Zodra.type :customer do
        string :name
        string :email
      end

      definition = Zodra::Definition.new(name: :response, kind: :object)
      definition.add_attribute(:total, type: :decimal)
      definition.add_attribute(:customer, type: :reference, reference_name: :customer)

      invoice = OpenStruct.new(
        total: 200,
        customer: OpenStruct.new(name: 'Acme', email: 'acme@example.com')
      )

      result = described_class.call(invoice, definition)

      expect(result['total']).to eq(200)
      expect(result['customer']).to eq({ 'name' => 'Acme', 'email' => 'acme@example.com' })
    end

    it 'serializes nil reference as nil' do
      Zodra.type :customer do
        string :name
      end

      definition = Zodra::Definition.new(name: :response, kind: :object)
      definition.add_attribute(:customer, type: :reference, reference_name: :customer)

      result = described_class.call(OpenStruct.new(customer: nil), definition)

      expect(result['customer']).to be_nil
    end

    it 'serializes array of referenced types' do
      Zodra.type :line_item do
        string :description
        decimal :price
      end

      definition = Zodra::Definition.new(name: :response, kind: :object)
      definition.add_attribute(:items, type: :array, of: :line_item)

      invoice = OpenStruct.new(
        items: [
          OpenStruct.new(description: 'Widget', price: 10),
          OpenStruct.new(description: 'Gadget', price: 20)
        ]
      )

      result = described_class.call(invoice, definition)

      expect(result['items']).to eq([
                                      { 'description' => 'Widget', 'price' => 10 },
                                      { 'description' => 'Gadget', 'price' => 20 }
                                    ])
    end

    it 'serializes array of primitives' do
      definition = Zodra::Definition.new(name: :response, kind: :object)
      definition.add_attribute(:tags, type: :array, of: :string)

      result = described_class.call(OpenStruct.new(tags: %w[ruby rails]), definition)

      expect(result['tags']).to eq(%w[ruby rails])
    end

    it 'serializes nil array as empty array' do
      definition = Zodra::Definition.new(name: :response, kind: :object)
      definition.add_attribute(:items, type: :array, of: :string)

      result = described_class.call(OpenStruct.new(items: nil), definition)

      expect(result['items']).to eq([])
    end

    it 'preserves false values from hash' do
      definition = build_definition(active: { type: :boolean })

      result = described_class.call({ active: false }, definition)

      expect(result['active']).to be(false)
    end

    it 'preserves false values from hash with string keys' do
      definition = build_definition(active: { type: :boolean })

      result = described_class.call({ 'active' => false }, definition)

      expect(result['active']).to be(false)
    end

    it 'uses as: alias for key name' do
      definition = Zodra::Definition.new(name: :response, kind: :object)
      definition.add_attribute(:pay_rate_guid, type: :string, as: :payRateGUID)

      result = described_class.call(OpenStruct.new(pay_rate_guid: 'abc-123'), definition)

      expect(result).to eq({ 'payRateGUID' => 'abc-123' })
    end

    it 'uses as: alias over key_format' do
      definition = Zodra::Definition.new(name: :response, kind: :object)
      definition.add_attribute(:pay_rate_guid, type: :string, as: :payRateGUID)

      result = described_class.call(OpenStruct.new(pay_rate_guid: 'abc-123'), definition, key_format: :camel)

      expect(result).to eq({ 'payRateGUID' => 'abc-123' })
    end

    it 'only includes attributes defined in schema' do
      definition = build_definition(name: { type: :string })
      object = OpenStruct.new(name: 'John', secret: 'hidden')

      result = described_class.call(object, definition)

      expect(result.keys).to eq(['name'])
    end
  end

  describe 'attribute blocks' do
    it 'calls block instead of extract_value for primitive' do
      definition = Zodra::Definition.new(name: :test, kind: :object)
      definition.add_attribute(:formatted_date, type: :string, block: ->(obj) { "DATE:#{obj.raw_date}" })

      object = OpenStruct.new(raw_date: '2026-01-15')

      result = described_class.call(object, definition)

      expect(result['formatted_date']).to eq('DATE:2026-01-15')
    end

    it 'passes context to block with arity 2' do
      definition = Zodra::Definition.new(name: :test, kind: :object)
      block = ->(obj, ctx) { ctx[:role] == :admin && obj.active }
      definition.add_attribute(:can_edit, type: :boolean, block:)

      object = OpenStruct.new(active: true)

      result = described_class.call(object, definition, context: { role: :admin })

      expect(result['can_edit']).to be(true)
    end

    it 'does not pass context to block with arity 1' do
      definition = Zodra::Definition.new(name: :test, kind: :object)
      definition.add_attribute(:label, type: :string, block: ->(obj) { obj.name.upcase })

      result = described_class.call(OpenStruct.new(name: 'test'), definition, context: { unused: true })

      expect(result['label']).to eq('TEST')
    end

    it 'uses standard extract_value when no block' do
      definition = build_definition(name: { type: :string })

      result = described_class.call(OpenStruct.new(name: 'standard'), definition)

      expect(result['name']).to eq('standard')
    end

    it 'uses block for reference and then serializes recursively' do
      Zodra.type :author do
        string :name
      end

      definition = Zodra::Definition.new(name: :test, kind: :object)
      block = ->(obj) { obj.send(:creator) }
      definition.add_attribute(:author, type: :reference, reference_name: :author, block:)

      object = OpenStruct.new(creator: OpenStruct.new(name: 'Alice'))

      result = described_class.call(object, definition)

      expect(result['author']).to eq({ 'name' => 'Alice' })
    end

    it 'uses block for array and then serializes each element' do
      Zodra.type :tag do
        string :label
      end

      definition = Zodra::Definition.new(name: :test, kind: :object)
      block = ->(obj) { obj.all_tags.select(&:visible) }
      definition.add_attribute(:tags, type: :array, of: :tag, block:)

      visible_tag = OpenStruct.new(label: 'ruby', visible: true)
      hidden_tag = OpenStruct.new(label: 'secret', visible: false)
      object = OpenStruct.new(all_tags: [visible_tag, hidden_tag])

      result = described_class.call(object, definition)

      expect(result['tags']).to eq([{ 'label' => 'ruby' }])
    end

    it 'propagates context recursively into nested references' do
      Zodra.type :nested do
        string :value
        boolean :permitted, block: ->(_obj, ctx) { ctx[:allowed] }
      end

      definition = Zodra::Definition.new(name: :test, kind: :object)
      definition.add_attribute(:child, type: :reference, reference_name: :nested)

      object = OpenStruct.new(child: OpenStruct.new(value: 'x', permitted: false))

      result = described_class.call(object, definition, context: { allowed: true })

      expect(result['child']['permitted']).to be(true)
    end

    it 'propagates context recursively into nested arrays' do
      Zodra.type :item do
        string :name
        string :note, block: ->(_obj, ctx) { ctx[:note] }
      end

      definition = Zodra::Definition.new(name: :test, kind: :object)
      definition.add_attribute(:items, type: :array, of: :item)

      object = OpenStruct.new(items: [OpenStruct.new(name: 'a', note: 'ignored')])

      result = described_class.call(object, definition, context: { note: 'from context' })

      expect(result['items'].first['note']).to eq('from context')
    end
  end

  describe 'strict serialization' do
    before { Zodra.configuration.strict_serialization = true }
    after { Zodra.configuration.strict_serialization = true }

    it 'raises MissingAttributeError for missing required attribute' do
      definition = build_definition(name: { type: :string })

      expect do
        described_class.call(OpenStruct.new, definition)
      end.to raise_error(Zodra::MissingAttributeError, /attribute :name not found/)
    end

    it 'does not raise for nullable attribute with nil value' do
      definition = build_definition(name: { type: :string, nullable: true })

      result = described_class.call(OpenStruct.new, definition)

      expect(result['name']).to be_nil
    end

    it 'does not raise for optional attribute with nil value' do
      definition = build_definition(name: { type: :string, optional: true })

      result = described_class.call(OpenStruct.new, definition)

      expect(result['name']).to be_nil
    end

    it 'does not raise when key exists with nil value on nullable attribute' do
      definition = build_definition(name: { type: :string, nullable: true })

      result = described_class.call({ name: nil }, definition)

      expect(result['name']).to be_nil
    end

    it 'includes full path for nested reference errors' do
      Zodra.type :address do
        string :city
      end

      Zodra.type :profile do
        reference :address, to: :address
      end

      definition = Zodra::Definition.new(name: :response, kind: :object)
      definition.add_attribute(:profile, type: :reference, reference_name: :profile)

      object = OpenStruct.new(profile: OpenStruct.new(address: OpenStruct.new))

      expect do
        described_class.call(object, definition, key_format: :keep)
      end.to raise_error(Zodra::MissingAttributeError) { |e|
        expect(e.path).to eq(%w[profile address city])
      }
    end

    it 'includes array index in path' do
      Zodra.type :entry do
        string :title
      end

      definition = Zodra::Definition.new(name: :test, kind: :object)
      definition.add_attribute(:entries, type: :array, of: :entry)

      object = OpenStruct.new(entries: [OpenStruct.new(title: 'ok'), OpenStruct.new])

      expect do
        described_class.call(object, definition, key_format: :keep)
      end.to raise_error(Zodra::MissingAttributeError) { |e|
        expect(e.path).to eq(%w[entries[1] title])
      }
    end

    it 'detects camelCase key hint for hash objects' do
      definition = build_definition(first_name: { type: :string })

      expect do
        described_class.call({ firstName: 'John' }, definition)
      end.to raise_error(Zodra::MissingAttributeError) { |e|
        expect(e.hints).to include(a_string_matching(/camelCase.*firstName/))
        expect(e.available_keys).to eq([:firstName])
      }
    end

    it 'does not raise when block returns nil for required attribute' do
      definition = Zodra::Definition.new(name: :test, kind: :object)
      definition.add_attribute(:computed, type: :string, block: ->(_obj) {})

      result = described_class.call(OpenStruct.new, definition)

      expect(result['computed']).to be_nil
    end

    it 'logs warning in non-strict mode instead of raising' do
      Zodra.configuration.strict_serialization = false
      logger = instance_double(Logger)
      allow(logger).to receive(:warn)
      Zodra.configuration.logger = logger

      definition = build_definition(name: { type: :string })

      result = described_class.call(OpenStruct.new, definition)

      expect(result['name']).to be_nil
      expect(logger).to have_received(:warn).with(a_string_matching(/attribute :name not found/))

      Zodra.configuration.logger = Logger.new($stderr)
    end

    describe 'error message format' do
      it 'shows similar key with did-you-mean for 1-char typo' do
        definition = build_definition(access_token: { type: :string })

        expect do
          described_class.call({ access_tokens: 'x' }, definition)
        end.to raise_error(Zodra::MissingAttributeError) { |e|
          expect(e.message).to include(':access_tokens')
          expect(e.message).to include('did you mean this?')
        }
      end

      it 'shows similar key for 2-char distance' do
        definition = build_definition(username: { type: :string })

        expect do
          described_class.call({ usernme: 'x' }, definition)
        end.to raise_error(Zodra::MissingAttributeError) { |e|
          expect(e.message).to include(':usernme')
        }
      end

      it 'shows similar key for prefix match' do
        definition = build_definition(access: { type: :string })

        expect do
          described_class.call({ access_token: 'x' }, definition)
        end.to raise_error(Zodra::MissingAttributeError) { |e|
          expect(e.message).to include(':access_token')
        }
      end

      it 'omits similar keys when no match' do
        definition = build_definition(zzz_foo: { type: :string })

        expect do
          described_class.call({ bar: 'x' }, definition)
        end.to raise_error(Zodra::MissingAttributeError) { |e|
          expect(e.message).not_to include('Similar')
        }
      end

      it 'truncates available keys beyond 5 with count' do
        hash = (1..8).to_h { |i| [:"key_#{i}", i] }
        definition = build_definition(missing: { type: :string })

        expect do
          described_class.call(hash, definition)
        end.to raise_error(Zodra::MissingAttributeError) { |e|
          expect(e.message).to include('(8):')
          expect(e.message).to include('...')
        }
      end

      it 'shows all available keys when 5 or fewer' do
        definition = build_definition(missing: { type: :string })

        expect do
          described_class.call({ a: 1, b: 2, c: 3 }, definition)
        end.to raise_error(Zodra::MissingAttributeError) { |e|
          expect(e.message).to include('(3):')
          expect(e.message).not_to include('...')
        }
      end

      it 'shows multiple similar keys without did-you-mean' do
        definition = build_definition(item: { type: :string })

        expect do
          described_class.call({ items: 'x', itam: 'y' }, definition)
        end.to raise_error(Zodra::MissingAttributeError) { |e|
          expect(e.message).to include('Similar keys:')
          expect(e.message).not_to include('did you mean this?')
        }
      end

      it 'omits available keys line for objects without .keys' do
        definition = build_definition(missing: { type: :string })

        expect do
          described_class.call(OpenStruct.new, definition)
        end.to raise_error(Zodra::MissingAttributeError) { |e|
          expect(e.message).not_to include('Available keys')
        }
      end

      it 'shows attribute type for primitives' do
        definition = build_definition(name: { type: :string })

        expect do
          described_class.call({ other: 'x' }, definition)
        end.to raise_error(Zodra::MissingAttributeError) { |e|
          expect(e.message).to include(':name (string)')
        }
      end

      it 'shows reference type with target' do
        Zodra.type :user do
          string :name
        end

        definition = Zodra::Definition.new(name: :test, kind: :object)
        definition.add_attribute(:author, type: :reference, reference_name: :user)

        expect do
          described_class.call({ other: 'x' }, definition)
        end.to raise_error(Zodra::MissingAttributeError) { |e|
          expect(e.message).to include(':author (reference → :user)')
        }
      end

      it 'shows array type with element type' do
        definition = Zodra::Definition.new(name: :test, kind: :object)
        definition.add_attribute(:tags, type: :array, of: :tag)

        expect do
          described_class.call({ other: 'x' }, definition)
        end.to raise_error(Zodra::MissingAttributeError) { |e|
          expect(e.message).to include(':tags (array of :tag)')
        }
      end
    end
  end

  private

  def build_definition(**attrs)
    definition = Zodra::Definition.new(name: :test, kind: :object)
    attrs.each { |attr_name, options| definition.add_attribute(attr_name, **options) }
    definition
  end
end
