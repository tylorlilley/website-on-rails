class GamesController < ApplicationController
  def show
    @game = Game.find_remembered(params[:id])
  end

  def index
    @games = Game.newest_first
  end
end
