source 'https://rubygems.org'
git_source(:github) { |repo| "https://github.com/#{repo}.git" }

ruby '3.4.13'

gem 'rails',                      '8.1.4.1'
gem 'haml',                       '7.5.2'
gem 'bootstrap',                  '= 4.3.1'
gem 'puma',                       '>= 6.4.3'
gem 'sass-rails',                 '5.1.0'
gem 'concurrent-ruby',            '>= 1.3.7'
gem "json",                       '~> 2.21'
gem "mutex_m"

group :development, :test do
  gem 'sqlite3', '>= 2.1'
  gem 'byebug',  '13.0', platforms: [:mri, :windows]
end

group :development do
  gem 'web-console',           '4.3.0'
  gem 'listen',                '3.10.1'
end

group :test do
  gem 'rails-controller-testing', '1.0.5'
  gem 'minitest',                 '5.11.3'
  gem 'minitest-reporters',       '1.3.8'
end

group :production do
  gem 'pg', '1.7.1'
end

# Windows does not include zoneinfo files, so bundle the tzinfo-data gem
gem 'tzinfo-data', platforms: [:windows, :jruby]

gem "csv", "~> 3.3"
