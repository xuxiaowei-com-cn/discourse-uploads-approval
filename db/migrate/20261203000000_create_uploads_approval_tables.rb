# frozen_string_literal: true

class CreateUploadsApprovalTables < ActiveRecord::Migration[8.0]
  def change
    create_table :uploads_approval_reviews do |t|
      t.bigint :upload_id, null: false
      t.bigint :user_id
      t.string :status, null: false, default: "pending"
      t.string :source
      t.bigint :reviewer_id
      t.datetime :reviewed_at
      t.text :reject_reason
      t.string :exemption_reason
      t.datetime :file_deleted_at
      t.timestamps
    end

    add_index :uploads_approval_reviews, :upload_id, unique: true
    add_index :uploads_approval_reviews, %i[status created_at]
    add_index :uploads_approval_reviews, :user_id
    add_index :uploads_approval_reviews, :reviewer_id
    add_index :uploads_approval_reviews, :reviewed_at

    create_table :uploads_approval_logs do |t|
      t.bigint :review_id
      t.bigint :upload_id, null: false
      t.bigint :reviewer_id
      t.string :action, null: false
      t.string :from_status
      t.string :to_status
      t.text :reason
      t.timestamps
    end

    add_index :uploads_approval_logs, :review_id
    add_index :uploads_approval_logs, %i[upload_id created_at]
    add_index :uploads_approval_logs, :reviewer_id

    # These indexes make filtering historical uploads by date/type practical.
    # They are additive and do not change upload behaviour.
    add_index :uploads, :created_at, if_not_exists: true
    add_index :uploads, :extension, if_not_exists: true
  end
end
