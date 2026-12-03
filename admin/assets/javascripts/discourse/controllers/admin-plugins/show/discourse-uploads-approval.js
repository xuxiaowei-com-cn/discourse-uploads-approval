import { tracked } from "@glimmer/tracking";
import Controller from "@ember/controller";
import { action } from "@ember/object";
import { service } from "@ember/service";
import { ajax } from "discourse/lib/ajax";
import { popupAjaxError } from "discourse/lib/ajax-error";
import { i18n } from "discourse-i18n";
import RejectUploadModal from "../../../components/modal/uploads-approval-reject";

const API = "/admin/plugins/discourse-uploads-approval/api";

export default class AdminPluginsShowDiscourseUploadsApprovalController extends Controller {
  @service dialog;
  @service modal;

  @tracked status = "needs_review";
  @tracked username = "";
  @tracked q = "";
  @tracked fileType = "all";
  @tracked from = "";
  @tracked to = "";
  @tracked page = 1;
  @tracked data = null;
  @tracked scan = null;
  @tracked busyUploadId = null;

  scanTimer = null;
  usernameSearchTimer = null;
  loadSequence = 0;

  get uploads() {
    return this.data?.uploads ?? this.model?.uploads ?? [];
  }

  get stats() {
    return this.data?.stats ?? this.model?.stats ?? {};
  }

  get total() {
    return this.data?.total ?? this.model?.total ?? 0;
  }

  get perPage() {
    return this.data?.per_page ?? this.model?.per_page ?? 50;
  }

  get totalPages() {
    return Math.max(1, Math.ceil(this.total / this.perPage));
  }

  get allowFileDeletion() {
    return (
      this.data?.allow_file_deletion ??
      this.model?.allow_file_deletion ??
      false
    );
  }

  get rejectReasonRequired() {
    return (
      this.data?.reject_reason_required ??
      this.model?.reject_reason_required ??
      true
    );
  }

  get allowNotifyUploader() {
    return (
      this.data?.allow_notify_uploader ??
      this.model?.allow_notify_uploader ??
      true
    );
  }

  get scanState() {
    return this.scan ?? this.data?.scan ?? this.model?.scan ?? { state: "idle" };
  }

  get scanRunning() {
    return this.scanState.state === "running";
  }

  get scanMessage() {
    const state = this.scanState;

    switch (state.state) {
      case "running":
        return i18n("uploads_approval.admin.scan_running", {
          processed: state.processed || 0,
          total: state.total || 0,
          created: state.created || 0,
          skipped: state.skipped || 0,
        });
      case "completed":
        return i18n("uploads_approval.admin.scan_completed", {
          total: state.total || 0,
          created: state.created || 0,
          skipped: state.skipped || 0,
        });
      case "failed":
        return i18n("uploads_approval.admin.scan_failed", {
          error: state.error || "",
        });
      default:
        return null;
    }
  }

  setup(model) {
    this.scan = model?.scan;
    if (this.scanRunning) {
      this.pollScan();
    }
  }

  statusLabel(status) {
    return i18n(`uploads_approval.status.${status}`);
  }

  @action
  async load(page = this.page) {
    const sequence = ++this.loadSequence;
    const params = new URLSearchParams({
      status: this.status,
      file_type: this.fileType,
      page: String(page),
    });

    if (this.username.trim()) {
      params.set("username", this.username.trim());
    }
    if (this.q.trim()) {
      params.set("q", this.q.trim());
    }
    if (this.from) {
      params.set("from", this.from);
    }
    if (this.to) {
      params.set("to", this.to);
    }

    try {
      const data = await ajax(`${API}/uploads.json?${params.toString()}`);
      if (sequence !== this.loadSequence) {
        return;
      }
      this.data = data;
      this.page = page;
    } catch (error) {
      if (sequence === this.loadSequence) {
        popupAjaxError(error);
      }
    }
  }

  @action
  applyFilters() {
    this.cancelUsernameSearch();
    this.load(1);
  }

  @action
  resetFilters() {
    this.cancelUsernameSearch();
    this.status = "needs_review";
    this.username = "";
    this.q = "";
    this.fileType = "all";
    this.from = "";
    this.to = "";
    this.load(1);
  }

  @action
  onStatusChange(event) {
    this.status = event.target.value;
  }

  @action
  onFileTypeChange(event) {
    this.fileType = event.target.value;
  }

  @action
  onUsernameInput(event) {
    this.username = event.target.value;
    this.scheduleUsernameSearch();
  }

  @action
  onUsernameKeydown(event) {
    if (event.key !== "Enter") {
      return;
    }

    event.preventDefault();
    this.cancelUsernameSearch();
    this.load(1);
  }

  scheduleUsernameSearch() {
    this.cancelUsernameSearch();
    this.usernameSearchTimer = setTimeout(() => {
      this.usernameSearchTimer = null;
      this.load(1);
    }, 300);
  }

  cancelUsernameSearch() {
    if (this.usernameSearchTimer) {
      clearTimeout(this.usernameSearchTimer);
      this.usernameSearchTimer = null;
    }
  }

  @action
  onSearchInput(event) {
    this.q = event.target.value;
  }

  @action
  onFromChange(event) {
    this.from = event.target.value;
  }

  @action
  onToChange(event) {
    this.to = event.target.value;
  }

  @action
  async approve(upload) {
    await this.performAction(upload, "approve");
  }

  @action
  reject(upload) {
    this.modal.show(RejectUploadModal, {
      model: {
        reasonRequired: this.rejectReasonRequired,
        allowFileDeletion: this.allowFileDeletion && !upload.file_deleted,
        notifyUploaderAvailable: this.allowNotifyUploader && !!upload.user,
        onReject: async (options) => {
          const result = await this.performAction(upload, "reject", {
            reason: options.reason,
            delete_file: options.deleteFile,
            notify_uploader: options.notifyUploader,
          });

          if (result?.delete_error) {
            this.dialog.alert(result.delete_error);
          }
        },
      },
    });
  }

  @action
  async reopen(upload) {
    await this.performAction(upload, "reopen");
  }

  @action
  deleteFile(upload) {
    this.dialog.yesNoConfirm({
      message: i18n("uploads_approval.admin.delete_file_confirm"),
      didConfirm: async () => {
        try {
          this.busyUploadId = upload.id;
          await ajax(`${API}/uploads/${upload.id}/file.json`, {
            type: "DELETE",
          });
          await this.load(this.page);
        } catch (error) {
          popupAjaxError(error);
        } finally {
          this.busyUploadId = null;
        }
      },
    });
  }

  async performAction(upload, action, data = {}) {
    try {
      this.busyUploadId = upload.id;
      const result = await ajax(`${API}/uploads/${upload.id}/${action}.json`, {
        type: "POST",
        data,
      });
      await this.load(this.page);
      return result;
    } catch (error) {
      popupAjaxError(error);
      return null;
    } finally {
      this.busyUploadId = null;
    }
  }

  @action
  async startScan() {
    try {
      const result = await ajax(`${API}/scan.json`, {
        type: "POST",
        data: {
          from: this.from,
          to: this.to,
          username: this.username.trim(),
          q: this.q.trim(),
          file_type: this.fileType,
        },
      });

      this.scan = result.status;

      if (result.started) {
        this.pollScan();
      } else if (result.reason === "empty") {
        this.dialog.alert(i18n("uploads_approval.admin.scan_empty"));
      } else if (result.reason === "running") {
        this.pollScan();
      }
    } catch (error) {
      popupAjaxError(error);
    }
  }

  @action
  refresh() {
    this.load(this.page);
  }

  pollScan() {
    if (this.scanTimer) {
      clearTimeout(this.scanTimer);
    }

    this.scanTimer = setTimeout(async () => {
      try {
        const result = await ajax(`${API}/scan.json`);
        this.scan = result.scan;

        if (result.scan?.state === "running") {
          this.pollScan();
        } else {
          this.load(1);
        }
      } catch (error) {
        popupAjaxError(error);
      }
    }, 3000);
  }

  @action
  nextPage() {
    if (this.page < this.totalPages) {
      this.load(this.page + 1);
    }
  }

  @action
  previousPage() {
    if (this.page > 1) {
      this.load(this.page - 1);
    }
  }

  willDestroy() {
    if (this.scanTimer) {
      clearTimeout(this.scanTimer);
    }
    this.cancelUsernameSearch();
    super.willDestroy();
  }
}
