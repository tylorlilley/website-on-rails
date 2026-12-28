require 'test_helper'

class PostsHelperTest < ActionView::TestCase

  def setup
    @post = Post.find_by(title: "Example Title")
  end

  test "formated date for" do
    assert_equal formated_date_for(@post), "October 7th, 2019"
    assert_equal formated_date_for(nil), ""
    @post.date = "2019-10-01"
    assert_equal formated_date_for(@post), "October 1st, 2019"
    @post.date = nil
    assert_equal formated_date_for(@post), ""
  end

  test "formated title for" do
    assert_equal formated_title_for(@post), "October 7th, 2019 - Example Title"
    assert_equal formated_title_for(nil), ""
    @post.title = nil
    assert_equal formated_title_for(@post), "October 7th, 2019"
    @post.date = nil
    assert_equal formated_title_for(@post), ""
  end

  test "formated intro for" do
    use_content "%p\n  This is a post's first paragraph. It has <i>two</i> sentences!\n%p\n  This is its second.\n"
    assert_equal formated_intro_for(@post).squish, "<p> This is a post's first paragraph. It has <i>two</i> sentences... #{link_to "(view more)", @post} </p>"
    assert_equal formated_intro_for(nil), ""
    use_content ""
    assert_equal formated_intro_for(@post), ""
  end

  test "formated body for" do
    use_content "This is a post's first paragraph. It has <i>two</i> sentences!\nThis is a concluding <a href=\"example.com\">paragraph</a>."
    assert_equal formated_body_for(@post), "<p>This is a post's first paragraph. It has <i>two</i> sentences!</p>" +
      "<p>This is a concluding <a href=\"example.com\">paragraph</a>.</p>"
    assert_equal formated_body_for(nil), ""
    use_content ""
    assert_equal formated_body_for(@post), ""
  end

  test "content for" do
    assert_equal content_for(@post), Rails.root.join("app/views/posts/content/_2007-03-09-no-title.html.haml").read
  end

  private

  # Stands in for the post's content file.
  def use_content(text)
    define_singleton_method(:content_for) { |_post| text }
  end
end
