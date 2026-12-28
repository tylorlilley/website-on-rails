require 'test_helper'

# Posts and games are kept in memory, so that the database can sleep while people read the site.
class RememberedTest < ActionDispatch::IntegrationTest

  # Every page needs its record before anything is remembered. These are added without the site noticing,
  # the way they are on the Neon website.
  def setup
    @cache, Rails.cache = Rails.cache, ActiveSupport::Cache::MemoryStore.new(coder: nil)
    @newest, *others = slugs_in(Post::PAGES).sort.reverse
    others.each { |slug| add_post(slug) unless Post.exists?(slug: slug) }
    add_post(@newest)
    slugs_in(Game::PAGES).each { |slug| Game.insert!({ slug: slug, name: slug, date: "2015-01-01" }) }
  end

  def teardown
    Rails.cache = @cache
  end

  test "visits after the first should not use the database" do
    pages = [root_path, post_path(@newest), post_path("2010-05-03-new-version-1-7"), game_path("eih")]
    pages.each { |page| get page }
    assert_no_queries do
      pages.each do |page|
        get page
        assert_response :success
      end
      get post_path("not-a-post")
      assert_response :not_found
    end
  end

  test "a post added on the Neon website should show up right away" do
    Post.where(slug: @newest).delete_all
    get root_path
    assert_select "h1", text: @newest, count: 0
    add_post(@newest)
    get root_path
    assert_select "h1", @newest
  end

  test "a post without a date should show up once it has one" do
    Post.where(slug: @newest).update_all(date: nil)
    get post_path(@newest)
    assert_response :not_found
    Post.where(slug: @newest).update_all(date: "2026-12-27")
    get post_path(@newest)
    assert_response :success
  end

  test "other changes on the Neon website should show up within a day" do
    get root_path
    Post.where(slug: @newest).update_all(title: "Another Title")
    get root_path
    assert_select "h1", @newest
    travel 25.hours
    get root_path
    assert_select "h1", "Another Title"
  end

  test "should find a record by its slug or its id" do
    post = Post.find_by(slug: @newest)
    assert_equal post, Post.find_remembered(@newest)
    assert_equal post, Post.find_remembered(post.id.to_s)
    assert_raises(ActiveRecord::RecordNotFound) { Post.find_remembered("0") }
  end

  test "previous and next should be the ones the database gives" do
    Post.all.each do |post|
      before = Post.where("date < ?", post.date).order(date: :desc).limit(1).first
      after = Post.where("date > ?", post.date).order(date: :asc).limit(1).first
      assert_equal [before, after], [post.previous, post.next]
    end
  end

  private

  def slugs_in(folder)
    Dir.glob("_*", base: folder).map { |filename| filename.delete_prefix("_").split(".").first }
  end

  def add_post(slug)
    Post.insert!({ slug: slug, title: slug, date: slug[0, 10] })
  end
end
