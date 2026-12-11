// 初期のフォルダ一覧（~ はホームフォルダ）。画面下の「フォルダの一覧を編集」で変えられる
const DEFAULT_FOLDERS_BY_OS = {
  mac: ["~/Claude", "~/Documents"],
  win: ["~\\Documents", "~"],
  other: ["~"]
};
let DEFAULT_FOLDERS = DEFAULT_FOLDERS_BY_OS.other;
const $ = (id) => document.getElementById(id);

function label(path) {
  const parts = path.replace(/[\\/]+$/, "").split(/[\\/]/);
  return `${parts[parts.length - 1]}  —  ${path}`;
}

function renderFolders(folders, selected) {
  const sel = $("folder");
  sel.innerHTML = "";
  for (const f of folders) {
    const o = document.createElement("option");
    o.value = f; o.textContent = label(f);
    if (f === selected) o.selected = true;
    sel.appendChild(o);
  }
  $("folders").value = folders.join("\n");
}

async function init() {
  const { os } = await chrome.runtime.getPlatformInfo();
  DEFAULT_FOLDERS = DEFAULT_FOLDERS_BY_OS[os] || DEFAULT_FOLDERS_BY_OS.other;
  if (os !== "mac") $("send").textContent = "実行する（Ctrl+Enter）";
  const s = await chrome.storage.local.get({ folders: DEFAULT_FOLDERS, lastFolder: null, draft: "" });
  renderFolders(s.folders, s.lastFolder);
  $("prompt").value = s.draft;
  $("prompt").focus();
  updateButton();
}

function updateButton() {
  $("send").disabled = $("prompt").value.trim() === "";
}

async function send() {
  const prompt = $("prompt").value.trim();
  if (!prompt) return;
  const folder = $("folder").value;
  $("send").disabled = true;
  $("status").textContent = "送信中…";
  let res;
  try {
    res = await chrome.runtime.sendNativeMessage("jp.claude_code_launcher", { prompt, folder });
  } catch (e) {
    res = { ok: false, error: "補助プログラムに接続できません（install.sh を実行してください）: " + e.message };
  }
  if (res && res.ok) {
    await chrome.storage.local.set({ lastFolder: folder, draft: "" });
    $("prompt").value = "";
    $("status").textContent = "実行を始めました。終わったら通知が出て、アプリで開きます。";
    setTimeout(() => window.close(), 1500);
  } else {
    $("status").textContent = (res && res.error) || "送信に失敗しました";
    $("status").classList.add("err");
    updateButton();
  }
}

$("prompt").addEventListener("input", () => {
  updateButton();
  chrome.storage.local.set({ draft: $("prompt").value });
});
$("prompt").addEventListener("keydown", (e) => {
  if (e.key === "Enter" && (e.metaKey || e.ctrlKey)) { e.preventDefault(); send(); }
});
$("send").addEventListener("click", send);
$("save").addEventListener("click", async () => {
  const folders = $("folders").value.split("\n").map((x) => x.trim()).filter(Boolean);
  const list = folders.length ? folders : DEFAULT_FOLDERS;
  await chrome.storage.local.set({ folders: list });
  renderFolders(list, $("folder").value);
  $("msg").textContent = "保存しました";
  setTimeout(() => ($("msg").textContent = ""), 1500);
});

init();
