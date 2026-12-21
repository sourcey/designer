# frozen_string_literal: true

module Designer
  module Attribute
    extend ActiveSupport::Concern

    class_methods do
      def acts_as_designer(options = {})
        # Keep the existing YAML array on the text column across Rails serialization APIs.
        coder = ActiveRecord::Coders::YAMLColumn.new("elements", Array)
        attribute :elements, ActiveRecord::Type::Serialized.new(ActiveRecord::Type::Text.new, coder)

        has_many_attached :attachments
      end
    end
  end
end
