import { fn } from "@ember/helper";
import { on } from "@ember/modifier";
import DButton from "discourse/ui-kit/d-button";
import UploadsApprovalPreview from "../../../components/uploads-approval-preview";
import DPageSubheader from "discourse/ui-kit/d-page-subheader";
import dFormatDate from "discourse/ui-kit/helpers/d-format-date";
import { i18n } from "discourse-i18n";

export default <template>
  <section class="admin-detail uploads-approval">
    <DPageSubheader
      @descriptionLabel={{i18n "uploads_approval.admin.description"}}
      @titleLabel={{i18n "uploads_approval.admin.title"}}
    >
      <:actions as |actions|>
        <actions.Default
          @action={{@controller.refresh}}
          @icon="arrows-rotate"
          @label="uploads_approval.admin.refresh"
        />
        <actions.Default
          @action={{@controller.startScan}}
          @disabled={{@controller.scanRunning}}
          @icon="magnifying-glass"
          @label="uploads_approval.admin.scan"
        />
      </:actions>
    </DPageSubheader>

    <div class="uploads-approval__links">
      <a href="/admin/plugins/discourse-uploads-approval/settings">
        {{i18n "uploads_approval.admin.settings"}}
      </a>
    </div>

    <div class="uploads-approval__stats">
      <div class="uploads-approval__stat">
        <span class="uploads-approval__stat-value">{{@controller.stats.total}}</span>
        <span class="uploads-approval__stat-label">{{i18n
            "uploads_approval.admin.total"
          }}</span>
      </div>
      <div class="uploads-approval__stat">
        <span class="uploads-approval__stat-value">{{@controller.stats.today}}</span>
        <span class="uploads-approval__stat-label">{{i18n
            "uploads_approval.admin.today"
          }}</span>
      </div>
      <div class="uploads-approval__stat uploads-approval__stat--attention">
        <span class="uploads-approval__stat-value">{{@controller.stats.needs_review}}</span>
        <span class="uploads-approval__stat-label">{{i18n
            "uploads_approval.admin.needs_review"
          }}</span>
      </div>
      <div class="uploads-approval__stat">
        <span class="uploads-approval__stat-value">{{@controller.stats.pending}}</span>
        <span class="uploads-approval__stat-label">{{i18n
            "uploads_approval.admin.pending"
          }}</span>
      </div>
      <div class="uploads-approval__stat">
        <span class="uploads-approval__stat-value">{{@controller.stats.approved}}</span>
        <span class="uploads-approval__stat-label">{{i18n
            "uploads_approval.admin.approved"
          }}</span>
      </div>
      <div class="uploads-approval__stat">
        <span class="uploads-approval__stat-value">{{@controller.stats.rejected}}</span>
        <span class="uploads-approval__stat-label">{{i18n
            "uploads_approval.admin.rejected"
          }}</span>
      </div>
      <div class="uploads-approval__stat">
        <span class="uploads-approval__stat-value">{{@controller.stats.exempt}}</span>
        <span class="uploads-approval__stat-label">{{i18n
            "uploads_approval.admin.exempt"
          }}</span>
      </div>
    </div>

    {{#if @controller.scanMessage}}
      <div
        class="uploads-approval__scan uploads-approval__scan--{{@controller.scanState.state}}"
      >
        {{@controller.scanMessage}}
      </div>
    {{/if}}

    <div class="uploads-approval__filters">
      <label class="uploads-approval__filter">
        <span>{{i18n "uploads_approval.admin.filters.status"}}</span>
        <select value={{@controller.status}} {{on "change" @controller.onStatusChange}}>
          <option value="needs_review">{{i18n
              "uploads_approval.admin.filters.needs_review"
            }}</option>
          <option value="unreviewed">{{i18n
              "uploads_approval.admin.filters.unreviewed"
            }}</option>
          <option value="pending">{{i18n "uploads_approval.admin.filters.pending"}}</option>
          <option value="approved">{{i18n "uploads_approval.admin.filters.approved"}}</option>
          <option value="rejected">{{i18n "uploads_approval.admin.filters.rejected"}}</option>
          <option value="exempt">{{i18n "uploads_approval.admin.filters.exempt"}}</option>
          <option value="all">{{i18n "uploads_approval.admin.filters.all"}}</option>
        </select>
      </label>

      <label class="uploads-approval__filter">
        <span>{{i18n "uploads_approval.admin.filters.file_type"}}</span>
        <select value={{@controller.fileType}} {{on "change" @controller.onFileTypeChange}}>
          <option value="all">{{i18n
              "uploads_approval.admin.filters.file_types.all"
            }}</option>
          <option value="images">{{i18n
              "uploads_approval.admin.filters.file_types.images"
            }}</option>
          <option value="attachments">{{i18n
              "uploads_approval.admin.filters.file_types.attachments"
            }}</option>
        </select>
      </label>

      <label class="uploads-approval__filter">
        <span>{{i18n "uploads_approval.admin.filters.username"}}</span>
        <input
          type="text"
          value={{@controller.username}}
          placeholder={{i18n "uploads_approval.admin.filters.username"}}
          {{on "input" @controller.onUsernameInput}}
          {{on "keydown" @controller.onUsernameKeydown}}
        />
      </label>

      <label class="uploads-approval__filter">
        <span>{{i18n "uploads_approval.admin.filters.search"}}</span>
        <input
          type="text"
          value={{@controller.q}}
          placeholder={{i18n "uploads_approval.admin.filters.search"}}
          {{on "input" @controller.onSearchInput}}
        />
      </label>

      <label class="uploads-approval__filter">
        <span>{{i18n "uploads_approval.admin.filters.from"}}</span>
        <input type="date" value={{@controller.from}} {{on "change" @controller.onFromChange}} />
      </label>

      <label class="uploads-approval__filter">
        <span>{{i18n "uploads_approval.admin.filters.to"}}</span>
        <input type="date" value={{@controller.to}} {{on "change" @controller.onToChange}} />
      </label>

      <div class="uploads-approval__filter-actions">
        <DButton
          @action={{@controller.applyFilters}}
          @icon="filter"
          @label="uploads_approval.admin.apply"
          class="btn-primary"
        />
        <DButton
          @action={{@controller.resetFilters}}
          @label="uploads_approval.admin.reset"
          class="btn-default"
        />
      </div>
    </div>

    {{#if @controller.uploads.length}}
      <table class="d-table uploads-approval__table">
        <thead>
          <tr>
            <th>{{i18n "uploads_approval.admin.columns.preview"}}</th>
            <th class="uploads-approval__id">{{i18n "uploads_approval.admin.columns.id"}}</th>
            <th>{{i18n "uploads_approval.admin.columns.file"}}</th>
            <th>{{i18n "uploads_approval.admin.columns.uploader"}}</th>
            <th>{{i18n "uploads_approval.admin.columns.uploaded_at"}}</th>
            <th>{{i18n "uploads_approval.admin.columns.status"}}</th>
            <th>{{i18n "uploads_approval.admin.columns.reviewer"}}</th>
            <th>{{i18n "uploads_approval.admin.columns.actions"}}</th>
          </tr>
        </thead>
        <tbody>
          {{#each @controller.uploads as |upload|}}
            <tr class="d-table__row">
              <td class="uploads-approval__preview-cell">
                {{#if upload.file_deleted}}
                  <span class="uploads-approval__placeholder">{{i18n
                      "uploads_approval.admin.file_deleted"
                    }}</span>
                {{else if upload.image}}
                  <UploadsApprovalPreview @upload={{upload}} />
                {{else}}
                  <span class="uploads-approval__file-icon">{{upload.extension}}</span>
                {{/if}}
              </td>

              <td class="uploads-approval__id">{{upload.id}}</td>

              <td>
                {{#if upload.file_deleted}}
                  {{upload.original_filename}}
                {{else}}
                  <a href={{upload.url}} target="_blank" rel="noopener noreferrer">
                    {{upload.original_filename}}
                  </a>
                {{/if}}
                <div class="uploads-approval__meta">
                  {{upload.human_filesize}}
                  {{#if upload.extension}}· {{upload.extension}}{{/if}}
                  {{#if upload.width}}· {{upload.width}}×{{upload.height}}{{/if}}
                </div>
                {{#if upload.exemption_reason}}
                  <div class="uploads-approval__meta">
                    {{i18n "uploads_approval.admin.exempt"}}:
                    {{upload.exemption_reason}}
                  </div>
                {{/if}}
              </td>

              <td>
                {{#if upload.user}}
                  <a href="/u/{{upload.user.username}}">{{upload.user.username}}</a>
                  <div class="uploads-approval__meta">
                    TL{{upload.user.trust_level}}
                    {{#if upload.user.admin}}· admin{{/if}}
                    {{#if upload.user.moderator}}· moderator{{/if}}
                  </div>
                {{else}}
                  -
                {{/if}}
              </td>

              <td>{{dFormatDate upload.created_at}}</td>

              <td>
                <span class="uploads-approval__status uploads-approval__status--{{upload.status}}">
                  {{@controller.statusLabel upload.status}}
                </span>
                {{#if upload.reject_reason}}
                  <div class="uploads-approval__reason">{{upload.reject_reason}}</div>
                {{/if}}
                {{#if upload.file_deleted}}
                  <div class="uploads-approval__meta">{{i18n
                      "uploads_approval.admin.file_deleted"
                    }}</div>
                {{/if}}
              </td>

              <td>
                {{#if upload.reviewer}}
                  {{upload.reviewer.username}}
                  {{#if upload.reviewed_at}}
                    <div class="uploads-approval__meta">{{dFormatDate
                        upload.reviewed_at
                      }}</div>
                  {{/if}}
                {{else}}
                  -
                {{/if}}
              </td>

              <td class="uploads-approval__actions">
                {{#unless (eq upload.status "approved")}}
                  <DButton
                    @action={{fn @controller.approve upload}}
                    @disabled={{eq @controller.busyUploadId upload.id}}
                    @icon="check"
                    @label="uploads_approval.admin.approve"
                    class="btn-primary btn-small"
                  />
                {{/unless}}

                {{#unless (eq upload.status "rejected")}}
                  <DButton
                    @action={{fn @controller.reject upload}}
                    @disabled={{eq @controller.busyUploadId upload.id}}
                    @icon="xmark"
                    @label="uploads_approval.admin.reject"
                    class="btn-danger btn-small"
                  />
                {{/unless}}

                {{#if (eq upload.status "approved")}}
                  <DButton
                    @action={{fn @controller.reopen upload}}
                    @disabled={{eq @controller.busyUploadId upload.id}}
                    @icon="arrow-rotate-left"
                    @label="uploads_approval.admin.reopen"
                    class="btn-default btn-small"
                  />
                {{/if}}
                {{#if (eq upload.status "rejected")}}
                  <DButton
                    @action={{fn @controller.reopen upload}}
                    @disabled={{eq @controller.busyUploadId upload.id}}
                    @icon="arrow-rotate-left"
                    @label="uploads_approval.admin.reopen"
                    class="btn-default btn-small"
                  />
                {{/if}}

                {{#if (eq upload.status "rejected")}}
                  {{#if @controller.allowFileDeletion}}
                    {{#unless upload.file_deleted}}
                      <DButton
                        @action={{fn @controller.deleteFile upload}}
                        @disabled={{eq @controller.busyUploadId upload.id}}
                        @icon="trash-can"
                        @label="uploads_approval.admin.delete_file"
                        class="btn-danger btn-small"
                      />
                    {{/unless}}
                  {{/if}}
                {{/if}}
              </td>
            </tr>
          {{/each}}
        </tbody>
      </table>

      <div class="uploads-approval__pagination">
        <DButton
          @action={{@controller.previousPage}}
          @disabled={{eq @controller.page 1}}
          @icon="chevron-left"
          @label="uploads_approval.admin.previous"
        />
        <span>{{i18n
            "uploads_approval.admin.page"
            current=@controller.page
            total=@controller.totalPages
          }}</span>
        <DButton
          @action={{@controller.nextPage}}
          @disabled={{eq @controller.page @controller.totalPages}}
          @icon="chevron-right"
          @label="uploads_approval.admin.next"
        />
      </div>
    {{else}}
      <p class="uploads-approval__empty">{{i18n "uploads_approval.admin.empty"}}</p>
    {{/if}}
  </section>
</template>
