class Post < ApplicationRecord
  extend Remembered

  PAGES = "app/views/posts/content"

  before_create :set_slug_to_default

  def to_param
    return nil unless persisted?
    slug
  end

  def previous
    Post.newest_first.find { |post| ([post.date, post.id] <=> [date, id]) == -1 }
  end

  def next
    Post.newest_first.reverse.find { |post| ([post.date, post.id] <=> [date, id]) == 1 }
  end

  private

  def set_slug_to_default
    self.slug = "#{self.date.to_s&.parameterize}-#{self.title&.parameterize}"
  end
end
