# frozen_string_literal: true

module ChatMentions
  EVERYONE = 'all'

  def self.mentioned_users(message, users)
    names = [EVERYONE, *users.map(&:name)].sort_by { |name| -name.size }
    mention = Regexp.new("@(#{Regexp.union(names).source})", Regexp::IGNORECASE)
    mentioned = message.scan(mention).map { |(name)| name.downcase }
    return users if mentioned.include?(EVERYONE)

    users.select { |user| mentioned.include?(user.name.downcase) }
  end
end
