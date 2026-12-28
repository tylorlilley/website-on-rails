class PostsController < ApplicationController
  def show
    @post = Post.find_remembered(params[:id])
  end

  def index
    @posts = Post.newest_first
  end
end
