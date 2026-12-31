# frozen_string_literal: true

require_relative 'base'

class Action < Base
  many_to_one :game
  many_to_one :user

  UNSTORED_KEYS = %w[id user created_at meta _client_id last_saved_id unsaved_actions].freeze

  unrestrict_primary_key

  def before_create
    self.action = action.except(*UNSTORED_KEYS)
    super
  end

  def to_h
    action.to_h.merge('id' => action_id, 'user' => user_id, 'created_at' => created_at_ts)
  end
end
