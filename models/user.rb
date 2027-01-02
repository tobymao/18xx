# frozen_string_literal: true

require_relative 'base'
require_relative '../assets/app/lib/settings'
require 'argon2'
require 'uri'
require_relative '../lib/email_canonical'

class User < Base
  one_to_many :games
  one_to_many :session
  one_to_many :game_users

  RESET_WINDOW = 60 * 30 # 30 minutes
  VERIFY_WINDOW = 60 * 60 * 24 # 24 hours
  VERIFY_RESEND_WINDOW = 60 * 2 # 2 minutes

  SETTINGS = (Lib::Settings::ROUTE_COLORS.size.times.flat_map do |index|
    %w[color dash width].map do |prop|
      "r#{index}_#{prop}"
    end
  end + %w[
    consent notifications webhook webhook_url webhook_user_id red_logo bg font bg2 font2 your_turn hotseat_game
    white yellow green brown gray red blue purple
    path_timeout route_timeout show_stats bg_stats
    is_async invite_only auto_routing
  ]).freeze

  def update_settings(params)
    self.settings ||= {}
    self.name = params['name'] if params['name']
    self.email = params['email'] if params['email']

    params.each do |key, value|
      settings[key] = value if SETTINGS.include?(key)
    end

    settings['is_async'] =
      if params['live'] == true
        false
      elsif params['async'].nil?
        true
      else
        params['async']
      end

    settings.delete('webhook_url') if settings['webhook'] != 'custom'
  end

  def reset_settings
    (SETTINGS - %w[consent]).each { |key| settings.delete(key) }
  end

  def self.canonical_email(email)
    EmailCanonical.normalize(email)
  end

  # Canonicalize before validation so validates_unique(:email) and the unique
  # index see the same form. Must be before_validation, not before_save.
  def before_validation
    self.email = self.class.canonical_email(email) if email
    super
  end

  def self.by_email(email)
    self[Sequel.function(:lower, :email) => canonical_email(email)] ||
      self[Sequel.function(:lower, :name) => email.to_s.downcase]
  end

  def reset_hashes
    now = Time.now.to_i / RESET_WINDOW
    (0..1).map { |i| Digest::MD5.hexdigest("#{password}#{now + i}") }
  end

  # Stateless, time-windowed verification token (mirrors reset_hashes, longer
  # window). Valid for ~24-48h via the current+next window pair.
  def verification_hashes
    now = Time.now.to_i / VERIFY_WINDOW
    (0..1).map { |i| Digest::MD5.hexdigest("verify-#{id}-#{email}-#{password}-#{now + i}") }
  end

  # Accounts created before email verification existed have no 'verified' key,
  # so they are grandfathered as verified. Only an explicit false blocks login.
  def verified?
    settings['verified'] != false
  end

  def verify!
    settings['verified'] = true
    save
  end

  def admin?
    settings['admin'] == true
  end

  def password=(new_password)
    raise 'Password cannot be empty' if new_password.empty?

    super(Argon2::Password.create(new_password))
  end

  def can_reset?
    settings['last_password_reset'].to_i < Time.now.to_i - RESET_WINDOW
  end

  def can_resend_verification?
    settings['last_verification_sent'].to_i < Time.now.to_i - VERIFY_RESEND_WINDOW
  end

  def record_turn_email!
    this.update(settings: Sequel.pg_jsonb_op(:settings).concat('email_sent' => Time.now.to_i))
  end

  def to_h(for_user: false)
    h = {
      id: id,
      name: name,
    }

    if for_user
      h[:email] = email
      h[:settings] = settings.to_h
    end

    h
  end

  def inspect
    "#{self.class.name} - id: #{id} name: #{name}"
  end

  def validate
    super
    validates_unique(:name, :email, message: 'is already registered', where: method(:same_ignoring_case))
    validates_format(/^.+$/, :name, message: 'may not be empty')
    validates_format(/^[^\s].*$/, :name, message: 'may not start with a whitespace')
    validates_format(/\A[^@\s]+@[^@\s]+\.[^@\s]+\z/, :email)

    validate_webhook_user_id
  end

  def same_ignoring_case(dataset, user, columns)
    dataset.where(columns.to_h { |column| [Sequel.function(:lower, column), Sequel.function(:lower, user[column])] })
  end

  def validate_webhook_user_id
    return if settings.to_h['webhook'].to_s.strip == ''

    user_id = settings.to_h['webhook_user_id'].to_s

    errors.add(:webhook_user_id, 'Webhook ID may not be empty') if user_id.strip.empty?
    errors.add(:webhook_user_id, 'Webhook ID may not contain spaces') if user_id.include?(' ')
  end
end
