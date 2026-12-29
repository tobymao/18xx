# frozen_string_literal: true

module Lib
  class HexChoiceSelector
    attr_reader :entity, :hex, :choices, :x, :y

    def initialize(hex, choices, coordinates, entity)
      @hex = hex
      @choices = choices
      @x, @y = coordinates
      @entity = entity
    end
  end
end
