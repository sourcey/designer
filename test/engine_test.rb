# frozen_string_literal: true

ENV["RAILS_ENV"] = "test"
require "rails/all"
require "sprockets/railtie"
require "webpacker"
require "designer"
require "tmpdir"

root = Dir.mktmpdir("designer")
at_exit { FileUtils.remove_entry(root) }
require "minitest/autorun"

FileUtils.mkdir_p(File.join(root, "app/controllers"))
File.write(File.join(root, "app/controllers/application_controller.rb"), "class ApplicationController < ActionController::Base\nend\n")

class DesignerHost < Rails::Application
  config.eager_load = false
  config.active_job.queue_adapter = :test
  config.secret_key_base = SecureRandom.hex(64)
  config.active_support.deprecation = :raise
  config.active_storage.service = :test
end

DesignerHost.config.root = root
DesignerHost.config.active_storage.service_configurations = {
  test: { service: "Disk", root: File.join(root, "storage") }
}
FileUtils.mkdir_p(File.join(root, "app/assets/config"))
FileUtils.touch(File.join(root, "app/assets/config/manifest.js"))
ENV["DATABASE_URL"] = "sqlite3::memory:"
DesignerHost.initialize!
DesignerHost.routes.draw { mount Designer::Engine => "/designer" }
require ActiveStorage::Engine.root.join("db/migrate/20170806125915_create_active_storage_tables").to_s
ActiveRecord::Migration.verbose = false
CreateActiveStorageTables.migrate(:up)
ActiveRecord::Base.connection.create_table(:articles) { |t| t.text :elements }

class Article < ActiveRecord::Base
  acts_as_designer
end

class DesignerHostTest < Minitest::Test
  def test_legacy_yaml
    article = Article.create!
    yaml = Article.connection.quote("---\n- text: legacy\n")
    Article.connection.execute("UPDATE articles SET elements = #{yaml} WHERE id = #{article.id}")
    assert_equal [{"text" => "legacy"}], article.reload.elements
    assert_raises(ActiveRecord::SerializationTypeMismatch) { article.update!(elements: "not an array") }
  end

  def test_composition
    record = Article.create!(elements: [{"type" => "heading", "text" => "Example"}])
    assert_equal record.elements, Article.find(record.id).elements
    assert_equal [], Article.new.elements
    assert_empty record.attachments
    record.attachments.attach(io: StringIO.new("example"), filename: "a.txt", content_type: "text/plain")
    assert_equal "example", record.reload.attachments.first.download
    assert_equal "/designer/articles/1/edit", Designer::Engine.routes.url_helpers.editor_path("articles", 1)
  end
end
