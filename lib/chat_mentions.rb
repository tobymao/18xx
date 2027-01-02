# frozen_string_literal: true

module ChatMentions
  EVERYONE = 'all'

  def self.mentioned_users(message, users)
    names = [EVERYONE, *users.map { |user| user.name.rstrip }].sort_by { |name| -name.size }
    mention = /@(#{Regexp.union(names).source})(?![[:word:]])/i
    mentioned = message.scan(mention).flatten.map(&:downcase)
    return users if mentioned.include?(EVERYONE)

    users.select { |user| mentioned.include?(user.name.rstrip.downcase) }
  end
end
