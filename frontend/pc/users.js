// PC-01・16・19・20 管理者ログインとユーザー設定
const loginScreen = document.getElementById("screen-PC-01");
const pcLayout = document.getElementById("pc-layout");
const demoSkip = document.getElementById("demo-skip");
const setupAdmin = document.getElementById("setup-admin");
const userForm = document.getElementById("user-form");
const loginForm = document.getElementById("admin-login");
const logoutButton = document.getElementById("admin-logout");
const addUser = document.getElementById("add-user");
const saveUser = document.getElementById("save-user");
const userLists = document.getElementById("user-lists");
const userRows = document.getElementById("user-rows");
const auditRows = document.getElementById("audit-rows");
const usersMessage = document.getElementById("users-message");
const userFields = userForm.elements;
let usersRequest;
let firstAdmin = false;
let editingId = null;

async function showLogin(message = "") {
  usersRequest?.abort();
  clearInterval(state.pollTimer);
  state.currentScreen = "PC-01";
  state.demo = false;
  document.title = "管理者ログイン | 中古スマホ検品システム";
  pcLayout.classList.add("hidden");
  loginScreen.classList.remove("hidden");
  loginForm.reset();
  userForm.reset();
  userRows.replaceChildren();
  auditRows.replaceChildren();
  loginForm.querySelector(".user-error").textContent = message;
  setupAdmin.classList.add("hidden");
  try {
    const { initial } = await apiFetch("/users/setup", { cache: "no-store", credentials: "omit" });
    setupAdmin.classList.toggle("hidden", !initial);
  } catch {
    loginForm.querySelector(".user-error").textContent = "初回登録の確認ができませんでした。接続を確認してください。";
  }
}

function enterHome(admin) {
  state.demo = !admin;
  // デモDBの検査員はID 1。実際の検査にはログインした管理者のIDを渡す。
  state.staffId = admin?.id ?? 1;
  firstAdmin = false;
  loginForm.reset();
  loginScreen.classList.add("hidden");
  pcLayout.classList.remove("initial-setup", "hidden");
  pcLayout.classList.toggle("demo-mode", state.demo);
  document.getElementById("admin-name").textContent = admin ? admin.display_name + "（管理者）" : "デモ版";
  logoutButton.disabled = false;
  logoutButton.textContent = admin ? "ログアウト" : "デモ版を終了";
  showScreen("PC-02");
}

function userDate(value, short = false) {
  if (!value) return "—";
  const date = new Date(value);
  return short ? homeDate.format(date).slice(5) : homeDate.format(date) + " " + workClock.format(date);
}

function userAction(row, text, action) {
  const button = document.createElement("button");
  button.className = "btn btn-sm";
  button.textContent = text;
  button.type = "button";
  button.addEventListener("click", action);
  row.append(button);
  return button;
}

function userEmpty(body, text) {
  const cell = body.insertRow().insertCell();
  cell.colSpan = body.parentElement.tHead.rows[0].cells.length;
  cell.textContent = text;
}

function renderUsers(data) {
  firstAdmin = data.initial;
  const me = data.users.find(person => person.id === data.current_id);
  document.getElementById("admin-name").textContent = me ? me.display_name + "（管理者）" : "";
  logoutButton.disabled = !me;
  addUser.disabled = false;
  userLists.classList.remove("hidden");
  const admins = data.users.filter(person => person.role === "ADMIN" && person.is_active);
  for (const person of data.users) {
    const row = userRows.insertRow();
    row.insertCell().textContent = person.display_name;
    row.insertCell().textContent = person.email;
    row.insertCell().textContent = person.role === "ADMIN" ? "管理者" : "検査員";
    const badge = document.createElement("span");
    badge.className = "badge " + (person.is_active ? "badge-ok" : "badge-na");
    badge.textContent = person.is_active ? "使える" : "停止中";
    row.insertCell().append(badge);
    const last = row.insertCell();
    last.textContent = userDate(person.last_login_at, true);
    last.title = userDate(person.last_login_at);
    const actions = row.insertCell();
    userAction(actions, "編集", () => openUserForm(person));
    const change = userAction(actions, person.is_active ? "停止" : "再開", () => changeStatus(person, change));
    if (admins.length === 1 && admins[0].id === person.id) {
      change.disabled = true;
      change.title = "最後の有効な管理者は停止できません。";
    }
  }
  if (firstAdmin) userEmpty(userRows, "「ユーザーを追加」から最初の管理者を登録してください。");
  const actions = {
    RECEPTION_CREATED: "端末を受け付けた", APPLICATION_LINKED: "申込を紐付けた",
    LOCK_ROUTE_SET: "ロックの判定を記録した", WEB_SESSION_SUBMITTED: "動作テストを送信した",
    FELICA_WIPE_RECORDED: "FeliCaの消去結果を記録した", RESET_JOB_SUCCEEDED: "初期化した",
    RESET_JOB_FAILED: "初期化に失敗した", LOGIN: "ログインした",
  };
  for (const log of data.logs) {
    const row = auditRows.insertRow();
    row.insertCell().textContent = userDate(log.occurred_at);
    row.insertCell().textContent = log.display_name || (log.actor_type === "DEVICE_WEB" ? "端末" : "システム");
    row.insertCell().textContent = log.account_action || actions[log.action_code] || log.action_code;
  }
  if (!data.logs.length) userEmpty(auditRows, "操作の記録はまだありません。");
}

async function loadUsers() {
  usersRequest?.abort();
  const request = new AbortController();
  usersRequest = request;
  userLists.classList.add("hidden");
  userRows.replaceChildren();
  auditRows.replaceChildren();
  addUser.disabled = true;
  if (state.demo) {
    usersMessage.textContent = "ユーザー設定を利用するには管理者ログインが必要です。 ";
    userAction(usersMessage, "管理者ログイン", () => location.reload());
    return;
  }
  usersMessage.textContent = "読み込み中…";
  try {
    const data = await apiFetch("/users", { signal: request.signal, cache: "no-store" });
    if (request.signal.aborted) return;
    usersMessage.textContent = "";
    renderUsers(data);
  } catch (error) {
    if (request.signal.aborted) return;
    if (error.status === 401) {
      showLogin("管理者として再度ログインしてください。");
    } else {
      usersMessage.textContent = "読み込みに失敗しました。";
      userAction(usersMessage, "再読み込み", loadUsers);
    }
  }
}

async function changeStatus(person, button) {
  const action = person.is_active ? "停止" : "再開";
  if (!confirm(person.display_name + "さんの利用を" + action + "しますか？")) return;
  button.disabled = true;
  try {
    await apiFetch("/users/" + person.id, {
      method: "PATCH", body: JSON.stringify({ is_active: !person.is_active }),
    });
    await loadUsers();
  } catch (error) {
    if (error.status === 401) return loadUsers();
    button.disabled = false;
    usersMessage.textContent = error.message;
  }
}

function clearUserErrors() {
  userForm.querySelectorAll("label .user-error").forEach(node => node.remove());
  userForm.querySelectorAll("[aria-invalid]").forEach(field => field.removeAttribute("aria-invalid"));
  userForm.querySelector("p").textContent = "";
}

function openUserForm(person = null) {
  editingId = person?.id ?? null;
  showScreen(person ? "PC-20" : "PC-19");
  userForm.reset();
  clearUserErrors();
  document.getElementById("user-form-title").textContent =
    "ユーザーと権限　／　" + (person?.display_name ?? (firstAdmin ? "最初の管理者" : "新しい管理者"));
  userFields.display_name.value = person?.display_name ?? "";
  userFields.email.value = person?.email ?? "";
  userFields.role.options[0].textContent = person?.role === "INSPECTOR" ? "検査員" : "管理者";
  userFields.is_active.value = person && !person.is_active ? "0" : "1";
  userFields.is_active.disabled = firstAdmin;
  for (const field of [userFields.password, userFields.confirmation]) {
    field.disabled = !!person;
    field.parentElement.classList.toggle("hidden", !!person);
  }
  userFields.last_login.parentElement.classList.toggle("hidden", !person);
  userFields.last_login.value = userDate(person?.last_login_at);
  saveUser.textContent = person ? "変更を保存" : "追加する";
  userFields.display_name.focus();
}

function userError(field, message) {
  const input = userFields[field];
  const error = document.createElement("span");
  error.className = "user-error";
  error.setAttribute("role", "alert");
  error.textContent = message;
  input.setAttribute("aria-invalid", "true");
  input.parentElement.append(error);
  input.focus();
}

userForm.addEventListener("submit", async event => {
  event.preventDefault();
  clearUserErrors();
  const body = {
    display_name: userFields.display_name.value.trim(), email: userFields.email.value.trim(),
    is_active: userFields.is_active.value === "1",
  };
  if (!body.display_name) return userError("display_name", "氏名を入力してください。");
  if (!userFields.email.validity.valid) return userError("email", "メールアドレスを正しく入力してください。");
  if (!editingId) {
    body.password = userFields.password.value;
    if (body.password.length < 8) return userError("password", "初期パスワードは8文字以上で入力してください。");
    if (body.password !== userFields.confirmation.value) return userError("confirmation", "パスワードが一致しません。");
  }
  saveUser.disabled = true;
  try {
    const saved = await apiFetch(editingId ? "/users/" + editingId : "/users", {
      method: editingId ? "PATCH" : "POST", body: JSON.stringify(body),
    });
    if (firstAdmin) return enterHome({ id: saved.id, display_name: body.display_name });
    showScreen("PC-16");
  } catch (error) {
    if (error.status === 401) return showLogin("管理者として再度ログインしてください。");
    if (error.field) return userError(error.field, error.message);
    userForm.querySelector("p").textContent = error.message;
  } finally {
    saveUser.disabled = false;
  }
});

loginForm.addEventListener("submit", async event => {
  event.preventDefault();
  const buttons = loginForm.querySelectorAll("button");
  buttons.forEach(button => button.disabled = true);
  loginForm.querySelector(".user-error").textContent = "";
  try {
    const admin = await apiFetch("/users/login", {
      method: "POST", body: JSON.stringify(Object.fromEntries(new FormData(loginForm))),
    });
    enterHome(admin);
  } catch (error) {
    loginForm.elements.password.value = "";
    loginForm.querySelector(".user-error").textContent = error.status === 401
      ? error.message : "ログインできませんでした。サーバーへの接続を確認してください。";
  } finally {
    buttons.forEach(button => button.disabled = false);
  }
});
demoSkip.addEventListener("click", () => enterHome(null));
setupAdmin.addEventListener("click", () => {
  firstAdmin = true;
  loginForm.reset();
  loginScreen.classList.add("hidden");
  pcLayout.classList.add("initial-setup");
  pcLayout.classList.remove("hidden");
  openUserForm();
});
logoutButton.addEventListener("click", async () => {
  try {
    if (!state.demo) await apiFetch("/users/logout", { method: "POST" });
    location.reload();
  } catch (error) {
    showAlert("ログアウトに失敗しました。再度お試しください。", "ng");
  }
});
addUser.addEventListener("click", () => openUserForm());
document.getElementById("cancel-user").addEventListener("click", () => firstAdmin ? showLogin() : showScreen("PC-16"));
