// PC-13: 一覧・詳細・CSVでは同じ検索結果と表示形式を使う。
const inventoryForm = document.getElementById("inventory-search");
const inventoryRows = document.getElementById("inventory-rows");
const inventoryMessage = document.getElementById("inventory-message");
const inventoryCount = document.getElementById("inventory-count");
const inventoryCsv = document.getElementById("inventory-csv");
const inventoryPages = document.getElementById("inventory-pages");
const inventoryHeaders = Array.from(document.querySelectorAll(".inventory-table th"), th => th.textContent);
const inventoryPageSize = 25;
let inventoryItems = [];
let inventoryPage = 0;
let inventoryRequest;

function inventoryValues(item) {
  return [
    item.inventory_code, item.model_name, item.imei, item.sale_grade, item.restriction,
    item.status, homeDate.format(new Date(item.registered_at)),
  ];
}

function openInventoryDetail(item) {
  const dialog = document.getElementById("inventory-detail");
  const list = dialog.querySelector("dl");
  list.replaceChildren();
  const fields = inventoryValues(item).map((value, index) => [inventoryHeaders[index], value]);
  fields.splice(2, 0, ["容量", item.capacity_gb == null ? null : item.capacity_gb + " GB"]);
  fields.push(["買取価格", item.buy_amount_yen.toLocaleString("ja-JP") + " 円"]);
  for (const [label, value] of fields) {
    const dt = document.createElement("dt");
    const dd = document.createElement("dd");
    dt.textContent = label;
    dd.textContent = value ?? "—";
    list.append(dt, dd);
  }
  dialog.showModal();
}

function renderInventoryPage(page) {
  inventoryPage = page;
  const start = page * inventoryPageSize;
  const total = inventoryItems.length;
  const pages = Math.ceil(total / inventoryPageSize);
  inventoryCount.textContent = total.toLocaleString("ja-JP") + " 件";
  inventoryRows.replaceChildren();
  for (const item of inventoryItems.slice(start, start + inventoryPageSize)) {
    const row = inventoryRows.insertRow();
    const [code, ...values] = inventoryValues(item);
    const button = document.createElement("button");
    button.type = "button";
    button.className = "inventory-link";
    button.textContent = code;
    button.setAttribute("aria-label", "管理番号 " + code + " の詳細");
    row.insertCell().append(button);
    for (const value of values) row.insertCell().textContent = value ?? "—";
    row.addEventListener("click", () => openInventoryDetail(item));
  }
  inventoryPages.classList.toggle("hidden", pages <= 1);
  document.getElementById("inventory-prev").disabled = page === 0;
  document.getElementById("inventory-next").disabled = page + 1 >= pages;
  document.getElementById("inventory-page").textContent = (page + 1) + " / " + pages;
}

async function loadInventory() {
  inventoryRequest?.abort();
  const request = new AbortController();
  inventoryRequest = request;
  const filters = Object.fromEntries(new FormData(inventoryForm));
  filters.keyword = filters.keyword.trim();
  inventoryCsv.disabled = true;
  inventoryRows.replaceChildren();
  inventoryPages.classList.add("hidden");
  inventoryCount.textContent = "";
  inventoryMessage.textContent = "在庫を読み込み中…";
  try {
    const { items, models } = await apiFetch("/inventory/search", {
      method: "POST", body: JSON.stringify(filters), signal: request.signal,
    });
    if (request.signal.aborted) return;
    const model = inventoryForm.elements.model;
    const selected = model.value;
    if (selected && !models.includes(selected)) models.push(selected);
    model.replaceChildren(new Option("機種", ""), ...models.map(name => new Option(name, name)));
    model.value = selected;
    inventoryItems = items;
    renderInventoryPage(0);
    inventoryMessage.textContent = items.length ? "" : Object.values(filters).some(Boolean)
      ? "条件に一致する端末がありません。" : "在庫に登録された端末はまだありません。";
    inventoryCsv.disabled = !items.length;
  } catch (error) {
    if (request.signal.aborted) return;
    inventoryMessage.textContent = "在庫の取得に失敗しました。もう一度「検索」を押してください。";
  }
}

inventoryCsv.addEventListener("click", () => {
  const rows = [inventoryHeaders, ...inventoryItems.map(inventoryValues)];
  downloadCsv("在庫一覧_" + homeDate.format(new Date()).replaceAll("/", ""), rows);
});
inventoryForm.addEventListener("submit", event => {
  event.preventDefault();
  loadInventory();
});
// reset イベントの既定動作で全入力が戻ってから再検索する。
inventoryForm.addEventListener("reset", () => setTimeout(loadInventory, 0));
document.getElementById("inventory-prev").addEventListener("click", () => renderInventoryPage(inventoryPage - 1));
document.getElementById("inventory-next").addEventListener("click", () => renderInventoryPage(inventoryPage + 1));
