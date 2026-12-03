import { tracked } from "@glimmer/tracking";
import Component from "@glimmer/component";
import { Textarea } from "@ember/component";
import { action } from "@ember/object";
import DButton from "discourse/ui-kit/d-button";
import DModal from "discourse/ui-kit/d-modal";
import { i18n } from "discourse-i18n";

export default class UploadsApprovalRejectModal extends Component {
  @tracked reason = "";

  get cannotSubmit() {
    return this.args.model.reasonRequired && this.reason.trim().length === 0;
  }

  @action
  submit() {
    if (this.cannotSubmit) {
      return;
    }

    this.args.model.onReject(this.reason.trim());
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
