import { tracked } from "@glimmer/tracking";
import Component from "@glimmer/component";
import { Textarea } from "@ember/component";
import { action } from "@ember/object";
import { on } from "@ember/modifier";
import DButton from "discourse/ui-kit/d-button";
import DModal from "discourse/ui-kit/d-modal";
import { i18n } from "discourse-i18n";

export default class UploadsApprovalRejectModal extends Component {
  @tracked reason = "";
  @tracked deleteFile = false;
  @tracked notifyUploader = false;

  get cannotSubmit() {
    return this.args.model.reasonRequired && this.reason.trim().length === 0;
  }

  get deleteFileAvailable() {
    return !!this.args.model.allowFileDeletion;
  }

  get notifyUploaderAvailable() {
    return !!this.args.model.notifyUploaderAvailable;
  }

  @action
  onDeleteFileChange(event) {
    this.deleteFile = event.target.checked;
  }

  @action
  onNotifyUploaderChange(event) {
    this.notifyUploader = event.target.checked;
  }

  @action
  submit() {
    if (this.cannotSubmit) {
      return;
    }

    this.args.model.onReject({
      reason: this.reason.trim(),
      deleteFile: this.deleteFile,
      notifyUploader: this.notifyUploader,
    });
    this.args.closeModal();
  }

  <template>
    <DModal
      class="uploads-approval-reject-modal"
      @closeModal={{@closeModal}}
      @title={{i18n "uploads_approval.admin.reject_title"}}
    >
      <:body>
        <p>{{i18n "uploads_approval.admin.reject_hint"}}</p>
        <Textarea @value={{this.reason}} class="uploads-approval-reject-modal__reason" />

        <p class="uploads-approval-reject-modal__hint">
          {{i18n "uploads_approval.admin.reject_default_hint"}}
        </p>

        {{#if this.deleteFileAvailable}}
          <div class="uploads-approval-reject-modal__option">
            <label>
              <input
                type="checkbox"
                checked={{this.deleteFile}}
                {{on "change" this.onDeleteFileChange}}
              />
              <span>{{i18n "uploads_approval.admin.reject_delete_file"}}</span>
            </label>
            <p class="uploads-approval-reject-modal__hint">
              {{i18n "uploads_approval.admin.reject_delete_file_hint"}}
            </p>
          </div>
        {{/if}}

        {{#if this.notifyUploaderAvailable}}
          <div class="uploads-approval-reject-modal__option">
            <label>
              <input
                type="checkbox"
                checked={{this.notifyUploader}}
                {{on "change" this.onNotifyUploaderChange}}
              />
              <span>{{i18n "uploads_approval.admin.reject_notify_uploader"}}</span>
            </label>
            <p class="uploads-approval-reject-modal__hint">
              {{i18n "uploads_approval.admin.reject_notify_uploader_hint"}}
            </p>
          </div>
        {{/if}}
      </:body>

      <:footer>
        <DButton
          @action={{this.submit}}
          @disabled={{this.cannotSubmit}}
          @label="uploads_approval.admin.reject_confirm"
          class="btn-danger"
        />
        <DButton
          @action={{@closeModal}}
          @label="uploads_approval.admin.cancel"
          class="btn-default"
        />
      </:footer>
    </DModal>
  </template>
}
