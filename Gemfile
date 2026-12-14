source "https://rubygems.org"

ruby "~> 3.3"

gem "rails", "~> 8.0"
gem "pg", "~> 1.5"
gem "puma", ">= 6.0"
gem "bcrypt", "~> 3.1"
gem "csv"

group :development, :test do
  gem "rspec-rails"
  gem "brakeman", require: false
  gem "bundler-audit", require: false
  gem "debug", platforms: %i[mri], require: "debug/prelude"
end
