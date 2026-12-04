# frozen_string_literal: true

require "rails_helper"

RSpec.describe DiscourseUploadsApproval::Notifier do
  fab!(:upload) { Fabricate(:upload, original_filename: "photo.png") }

  describe ".relative_url" do
    it "keeps a relative upload path unchanged" do
      upload.update_column(:url, "/uploads/default/original/1X/photo.png")

      expect(described_class.relative_url(upload)).to eq(
        "/uploads/default/original/1X/photo.png"
      )
    end

    it "strips the host from a protocol-relative URL" do
      upload.update_column(
        :url,
        "//127.0.0.1/uploads/default/original/1X/photo.png"
      )

      expect(described_class.relative_url(upload)).to eq(
        "/uploads/default/original/1X/photo.png"
      )
    end

    it "strips the host from an absolute URL" do
      upload.update_column(
        :url,
        "https://example.com/uploads/default/original/1X/photo.png"
      )

      expect(described_class.relative_url(upload)).to eq(
        "/uploads/default/original/1X/photo.png"
      )
    end
  end
end
