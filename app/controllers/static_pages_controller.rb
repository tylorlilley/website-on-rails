class StaticPagesController < ApplicationController
  def home
    @post = Post.newest_first.first
  end

  def help
  end

  def about
  end

  def contact
  end

  def follow
  end

  def privacy
  end
end
