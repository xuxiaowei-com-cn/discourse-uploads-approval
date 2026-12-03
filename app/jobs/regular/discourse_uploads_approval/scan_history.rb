# frozen_string_literal: true

module Jobs
  module DiscourseUploadsApproval
    class ScanHistory < ::Jobs::Base
      sidekiq_options retry: 1

      def execute(args = {})
        ::DiscourseUploadsApproval::HistoryScanner.process_batch(
          filters: (args["filters"] || {}).symbolize_keys,
          last_id: args["last_id"].to_i,
          processed: args["processed"].to_i,
          created: args["created"].to_i,
          skipped: args["skipped"].to_i,
        )
      end
    end
  end
end
