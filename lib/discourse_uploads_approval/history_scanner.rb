# frozen_string_literal: true

module ::DiscourseUploadsApproval
  # Scans historical uploads and creates pending review records in batches.
  # The scan only inserts review rows; it never changes uploads or posts.
  module HistoryScanner
    KEY = "history_scan"
    STALE_AFTER = 2.hours

    module_function

    def status
      PluginStore.get(PLUGIN_NAME, KEY) || { "state" => "idle" }
    end

    def running?
      status["state"] == "running"
    end

    def preview(params = {})
      Query.scan_scope(params).count
    end

    def start!(params = {}, started_by: nil)
      current = status
      if current["state"] == "running" && !stale?(current)
        return { started: false, reason: "running", status: current }
      end

      filters = normalize_filters(params)
      total = preview(filters)

      if total.zero?
        state = {
          "state" => "completed",
          "total" => 0,
          "processed" => 0,
          "created" => 0,
          "skipped" => 0,
          "last_id" => 0,
          "filters" => filters,
          "started_at" => Time.zone.now.iso8601,
          "finished_at" => Time.zone.now.iso8601,
          "started_by_id" => started_by&.id,
        }
        PluginStore.set(PLUGIN_NAME, KEY, state)
        return { started: false, reason: "empty", status: state }
      end

      state = {
        "state" => "running",
        "total" => total,
        "processed" => 0,
        "created" => 0,
        "skipped" => 0,
        "last_id" => 0,
        "filters" => filters,
        "started_at" => Time.zone.now.iso8601,
        "finished_at" => nil,
        "started_by_id" => started_by&.id,
        "error" => nil,
      }
      PluginStore.set(PLUGIN_NAME, KEY, state)

      Jobs.enqueue(
        ::Jobs::DiscourseUploadsApproval::ScanHistory,
        filters: filters,
        last_id: 0,
        processed: 0,
        created: 0,
        skipped: 0,
      )

      { started: true, status: state }
    end

    def process_batch(filters:, last_id:, processed:, created:, skipped:)
      state = status
      return if state["state"] != "running"

      batch_size = SiteSetting.uploads_approval_scan_batch_size.to_i
      batch_size = 500 if batch_size <= 0

      batch =
        Query
          .scan_scope(filters)
          .where("uploads.id > ?", last_id.to_i)
          .order("uploads.id ASC")
          .limit(batch_size)
          .includes(:user)
          .to_a

      existing_ids = Review.where(upload_id: batch.map(&:id)).pluck(:upload_id).to_set
      now = Time.zone.now
      rows = []

      batch.each do |upload|
        processed += 1

        if existing_ids.include?(upload.id)
          skipped += 1
          next
        end

        result = Classifier.call(upload)
        if result.status == "pending"
          rows << {
            upload_id: upload.id,
            user_id: upload.user_id,
            status: "pending",
            source: "history",
            created_at: now,
            updated_at: now,
          }
        else
          skipped += 1
        end
      end

      inserted = rows.any? ? Review.insert_all(rows, unique_by: :upload_id) : []
      created += inserted.length
      last_id = batch.last&.id || last_id

      state.merge!(
        "processed" => processed,
        "created" => created,
        "skipped" => skipped,
        "last_id" => last_id,
      )

      if batch.length >= batch_size
        PluginStore.set(PLUGIN_NAME, KEY, state)
        Jobs.enqueue(
          ::Jobs::DiscourseUploadsApproval::ScanHistory,
          filters: filters,
          last_id: last_id,
          processed: processed,
          created: created,
          skipped: skipped,
        )
      else
        state["state"] = "completed"
        state["finished_at"] = Time.zone.now.iso8601
        PluginStore.set(PLUGIN_NAME, KEY, state)
      end
    rescue => e
      failure = status
      failure["state"] = "failed"
      failure["error"] = "#{e.class}: #{e.message}"
      failure["finished_at"] = Time.zone.now.iso8601
      PluginStore.set(PLUGIN_NAME, KEY, failure)
      Rails.logger.error(
        "[uploads_approval] historical scan failed: #{e.class}: #{e.message}\n#{e.backtrace&.first(10)&.join("\n")}",
      )
    end

    def normalize_filters(params)
      params = params.to_h.symbolize_keys
      file_type = params[:file_type].to_s
      file_type = "all" if !%w[all images attachments].include?(file_type)

      {
        "from" => normalize_time(params[:from]),
        "to" => normalize_time(params[:to]),
        "username" => params[:username].presence,
        "q" => params[:q].presence,
        "file_type" => file_type,
      }.compact
    end

    def normalize_time(value)
      return if value.blank?
      return value.iso8601 if value.respond_to?(:iso8601)

      value.to_s
    end

    def stale?(state)
      started_at = state["started_at"]
      return true if started_at.blank?

      Time.zone.parse(started_at) < STALE_AFTER.ago
    rescue ArgumentError
      true
    end
  end
end
