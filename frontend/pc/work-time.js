// PC-15 作業時間
const workForm = document.getElementById("work-search");
const workFields = workForm.elements;
const workCsv = document.getElementById("work-csv");
const workSummary = document.getElementById("work-summary");
const workRecords = document.getElementById("work-records");
const workCount = document.getElementById("work-count");
const workClock = new Intl.DateTimeFormat("ja-JP", {
  hour: "2-digit", minute: "2-digit", hourCycle: "h23", timeZone: "Asia/Tokyo",
});
let workRequest;

function workDuration(seconds) {
  if (seconds == null) return "作業中";
  const rounded = Math.round(seconds);
  return [Math.floor(rounded / 60), rounded % 60].map(n => String(n).padStart(2, "0")).join(":");
}

function workOptions(select, choices) {
  const current = select.value;
  select.replaceChildren(new Option("すべて", ""), ...choices.map(([id, label]) => new Option(label, id)));
  select.value = current;
  if (select.selectedIndex < 0) select.selectedIndex = 0;
}

function workTable(body, rows, message) {
  body.replaceChildren();
  if (!rows.length) {
    const cell = body.insertRow().insertCell();
    cell.colSpan = body.parentElement.tHead.rows[0].cells.length;
    cell.className = "work-empty";
    cell.textContent = message;
    return;
  }
  for (const values of rows) {
    const row = body.insertRow();
    for (const value of values) row.insertCell().textContent = value ?? "—";
  }
}

async function loadWorkTime() {
  if (!workFields.start.value && !workFields.end.value) {
    const today = homeDate.format(new Date()).replaceAll("/", "-");
    workFields.start.value = today.slice(0, 8) + "01";
    workFields.end.value = today;
  }
  workFields.end.setCustomValidity(workFields.start.valueAsNumber > workFields.end.valueAsNumber
    ? "終了日は開始日以降にしてください。" : "");
  if (!workForm.reportValidity()) return;

  workRequest?.abort();
  const request = new AbortController();
  workRequest = request;
  const params = new URLSearchParams(new FormData(workForm));
  const submitted = params.toString();
  if (!params.get("staff_id")) params.delete("staff_id");
  workCsv.disabled = true;
  workCount.textContent = "";
  workTable(workSummary, [], "集計中…");
  workTable(workRecords, [], "読み込み中…");
  try {
    const data = await apiFetch("/work-time?" + params, { signal: request.signal });
    if (request.signal.aborted) return;
    workOptions(workFields.staff_id, data.staff.map(person => [person.id, person.display_name]));
    workOptions(workFields.stage, Object.entries(data.stages));
    const note = data.staff_source === "reception" ? "担当者は案件の受付担当者です。" : "";
    document.getElementById("work-note").textContent = note;
    const summary = data.summary.map(item => [
      item.stage, item.count.toLocaleString("ja-JP") + "件", workDuration(item.average), workDuration(item.total),
    ]);
    const records = data.records.map(item => {
      const start = new Date(item.started_at);
      return [homeDate.format(start) + " " + workClock.format(start), item.inventory_code,
        item.staff, item.stage, workDuration(item.seconds)];
    });
    workTable(workSummary, summary, "条件に一致する完了済みの工程はありません。");
    workTable(workRecords, records.map(([date, ...rest]) => [date.slice(5), ...rest]),
      "条件に一致する作業記録はありません。");
    workRecords.closest(".work-log").scrollTop = 0;
    workCount.textContent = records.length.toLocaleString("ja-JP") + " 件";
    workCsv.disabled = !records.length || submitted !== new URLSearchParams(new FormData(workForm)).toString();
    workCsv.onclick = () => downloadCsv("作業時間_" + params.get("start") + "_" + params.get("end"), [
      ["工程ごとの集計"], ["工程", "完了件数", "平均時間（分：秒）", "合計時間（分：秒）"],
      ...summary, [], ["作業の記録", note],
      ["開始日時", "管理番号", "担当者", "工程", "時間（分：秒）"], ...records,
    ]);
  } catch (error) {
    if (request.signal.aborted) return;
    workTable(workSummary, [], "集計できませんでした。");
    workTable(workRecords, [], "作業記録の取得に失敗しました。もう一度「検索」を押してください。");
    workCount.textContent = "取得失敗";
  }
}

workForm.addEventListener("input", () => {
  workFields.end.setCustomValidity("");
  workCsv.disabled = true;
});
workForm.addEventListener("submit", event => {
  event.preventDefault();
  loadWorkTime();
});
document.getElementById("work-home").addEventListener("click", () => showScreen("PC-02"));
