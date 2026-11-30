# frozen_string_literal: true
module JMESPath
  # @api private
  module Util
    # Classes of simple JSON values, which are compared with `==`.
    SCALARS = {
      String => true, Integer => true, Float => true,
      NilClass => true, TrueClass => true, FalseClass => true
    }.compare_by_identity.freeze

    class << self
      # Determines if a value is false as defined by JMESPath:
      #
      #   https://github.com/jmespath/jmespath.site/blob/master/docs/proposals/improved-filters.rst#and-expressions-1
      #
      def falsey?(value)
        !value ||
          (value.respond_to?(:to_ary) && value.to_ary.empty?) ||
          (value.respond_to?(:to_hash) && value.to_hash.empty?) ||
          (value.respond_to?(:to_str) && value.to_str.empty?) ||
          (value.respond_to?(:entries) && !value.entries.any?)
        # final case necessary to support Enumerable and Struct
      end

      def as_json(value)
        if value.respond_to?(:to_ary)
          value.to_ary.map { |e| as_json(e) }
        elsif value.respond_to?(:to_hash)
          hash = {}
          value.to_hash.each_pair { |k, v| hash[k] = as_json(v) }
          hash
        elsif value.respond_to?(:to_str)
          value.to_str
        else
          value
        end
      end

      # Returns true if two values are equal as JSON values.
      #
      # This walks the values instead of comparing copies of them with `==`,
      # so that it can remember which arrays and hashes it has compared. An
      # expression can build a value that references the same array many
      # times, for example with `[@, @]`, and comparing the array again for
      # every reference can take exponential time.
      def json_equal?(left, right, compared = nil)
        # most comparisons are between two simple values
        return left == right if SCALARS[left.class] && SCALARS[right.class]

        left = to_json_type(left)
        right = to_json_type(right)
        if left.is_a?(Array) && right.is_a?(Array)
          compared ||= {}.compare_by_identity
          return true if compared_before?(compared, left, right)
          left.size == right.size &&
            (0...left.size).all? { |i| json_equal?(left[i], right[i], compared) }
        elsif left.is_a?(Hash) && right.is_a?(Hash)
          compared ||= {}.compare_by_identity
          return true if compared_before?(compared, left, right)
          left.size == right.size &&
            left.all? { |(key, value)| right.key?(key) && json_equal?(value, right[key], compared) }
        else
          left == right
        end
      end

      private

      # Converts array-like, hash-like and string-like objects to an Array,
      # Hash or String. Nested values are not converted.
      def to_json_type(value)
        if value.respond_to?(:to_ary)
          value.to_ary
        elsif value.respond_to?(:to_hash)
          hash = value.to_hash
          # a hash that compares its keys by identity cannot look up an equal key
          hash.compare_by_identity? ? {}.update(hash) : hash
        elsif value.respond_to?(:to_str)
          value.to_str
        else
          value
        end
      end

      # Returns true if this pair of arrays or hashes was compared before,
      # and remembers the pair otherwise. The comparison stops at the first
      # difference, so a pair that was compared before was equal.
      def compared_before?(compared, left, right)
        return true if left.equal?(right)
        others = (compared[left] ||= {}.compare_by_identity)
        return true if others.key?(right)
        others[right] = true
        false
      end
    end
  end
end
