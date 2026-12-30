
const API_BASE = "/api/v1";
let state = { files: [], credentials: null };

const $ = s => document.querySelector(s);
const $$ = s => document.querySelectorAll(s);

function esc(v) {
  return String(v ?? "").replace(/[&<>"']/g, m => ({
    "&":"&amp;","<":"&lt;",">":"&gt;",'"':"&quot;","'":"&#039;"
  }[m]));
}

function toast(msg) {
  const t = $("#toast");
  if (!t) return;
  t.textContent = msg;
  t.classList.add("show");
  setTimeout(() => t.classList.remove("show"), 2200);
}

function askConfirmation(title, message, confirmText = "Confirmar", danger = false) {
  return new Promise(resolve => {
    const modal = $("#confirm-modal");
    if (!modal) {
      resolve(true);
      return;
    }

    $("#confirm-title").textContent = title;
    $("#confirm-message").textContent = message;
    $("#confirm-action").textContent = confirmText;
    $("#confirm-action").classList.toggle("danger", danger);
    modal.classList.add("open");

    const finish = result => {
      modal.classList.remove("open");
      $("#confirm-action").onclick = null;
      $("#confirm-cancel").onclick = null;
      modal.onclick = null;
      resolve(result);
    };

    $("#confirm-action").onclick = () => finish(true);
    $("#confirm-cancel").onclick = () => finish(false);
    modal.onclick = e => {
      if (e.target === modal) finish(false);
    };
  });
}

function statusLabel(s) {
  return s === "online" ? "Online" : s === "offline" ? "Offline" : "Oculto";
}

const logoutButton = $("#logout-btn");
if (logoutButton) {
  logoutButton.onclick = async () => {
    try {
      await fetch("/api/auth/logout", {method:"POST"});
    } finally {
      location.replace("/login.html");
    }
  };
}

function apiFileUrl(id) {
  return `${API_BASE}/files/${encodeURIComponent(id)}/download`;
}

function card(f) {
  const hasBinary = Boolean(f.hasFile);
  return `<article class="file-card">
    <div class="file-top">
      ${f.hasImage ? `<img class="file-option-image" src="/api/admin/files/${encodeURIComponent(f.id)}/image" alt="Imagem de ${esc(f.name)}">` : ""}
      <div>
        <div class="file-name">${esc(f.name)}</div>
        <div class="file-meta">${esc(f.description || "Sem descrição")}</div>
      </div>
      <span class="badge ${esc(f.status)}">${statusLabel(f.status)}</span>
    </div>
    <div class="file-bottom">
      <div class="file-info">
        ${f.kind === "avatar" ? "Avatar" : "Patch .3105"} • Opção ${esc(f.option)} • v${esc(f.version)} • ${esc(f.filename || "sem arquivo")}
        ${hasBinary ? " • arquivo enviado" : " • demonstração"}
      </div>
      <div class="actions">
        <button class="small-btn" onclick="editFile('${f.id}')">Editar</button>
        <button class="small-btn" onclick="cycleStatus('${f.id}')">${f.status === "online" ? "Desativar" : "Ativar"}</button>
        <button class="small-btn" onclick="toggleHidden('${f.id}')">${f.status === "hidden" ? "Mostrar" : "Ocultar"}</button>
        ${hasBinary && f.status === "online" ? `<button class="small-btn" onclick="copyDownload('${f.id}')">Copiar URL</button>` : ""}
        <button class="small-btn" onclick="removeFile('${f.id}')">Excluir</button>
      </div>
    </div>
  </article>`;
}

async function api(path, options = {}) {
  const res = await fetch(path, {
    ...options,
    headers: { ...(options.body instanceof FormData ? {} : {"Content-Type":"application/json"}), ...(options.headers || {}) }
  });
  const data = await res.json().catch(() => ({}));
  if (res.status === 401) { location.replace("/login.html"); throw new Error("Login administrativo necessário."); }
  if (!res.ok) throw new Error(data.error || `HTTP ${res.status}`);
  return data;
}

async function loadState() {
  const data = await api("/api/admin/state");
  state.files = data.files || [];
  state.credentials = data.credentials || null;
  render();
  renderCredentials();
}

function render() {
  const files = state.files;
  const online = files.filter(f => f.status === "online").length;
  const off = files.filter(f => f.status === "offline").length;
  const hidden = files.filter(f => f.status === "hidden").length;

  if ($("#stat-total")) $("#stat-total").textContent = files.length;
  if ($("#stat-online")) $("#stat-online").textContent = online;
  if ($("#stat-offline")) $("#stat-offline").textContent = off;
  if ($("#stat-hidden")) $("#stat-hidden").textContent = hidden;

  if ($("#recent-files")) $("#recent-files").innerHTML = files.slice(-4).reverse().map(card).join("") || empty();
  const q = ($("#search")?.value || "").toLowerCase();
  const st = $("#filter-status")?.value || "all";
  const op = $("#filter-option")?.value || "all";

  if ($("#all-files")) {
    $("#all-files").innerHTML = files.filter(f =>
      (!q || `${f.name} ${f.filename || ""}`.toLowerCase().includes(q)) &&
      (st === "all" || f.status === st) &&
      (op === "all" || f.option === op)
    ).map(card).join("") || empty();
  }
  if ($("#option1-files")) $("#option1-files").innerHTML = files.filter(f => f.option === "1").map(card).join("") || empty();
  if ($("#option2-files")) $("#option2-files").innerHTML = files.filter(f => f.option === "2").map(card).join("") || empty();
}

function empty() {
  return `<div class="panel" style="grid-column:1/-1;color:#8d8295">Nenhum arquivo encontrado.</div>`;
}

async function cycleStatus(id) {
  try {
    const f = state.files.find(x => x.id === id);
    if (!f) return;
    const next = f.status === "online" ? "offline" : "online";
    await api(`/api/admin/files/${id}/status`, {method:"PATCH", body:JSON.stringify({status:next})});
    await loadState();
    toast(`Arquivo ${statusLabel(next).toLowerCase()}.`);
  } catch (e) { toast(e.message); }
}
window.cycleStatus = cycleStatus;

async function toggleHidden(id) {
  try {
    const f = state.files.find(x => x.id === id);
    if (!f) return;
    const next = f.status === "hidden" ? "offline" : "hidden";
    await api(`/api/admin/files/${id}/status`, {method:"PATCH", body:JSON.stringify({status:next})});
    await loadState();
    toast(next === "hidden" ? "Arquivo ocultado." : "Arquivo visível.");
  } catch (e) { toast(e.message); }
}
window.toggleHidden = toggleHidden;

async function removeFile(id) {
  const confirmDelete = $("#confirm-delete")?.checked;
  if (confirmDelete) {
    const ok = await askConfirmation(
      "Excluir arquivo",
      "Tem certeza que deseja excluir este arquivo do servidor? O arquivo físico também será removido.",
      "Excluir",
      true
    );
    if (!ok) return;
  }
  try {
    await api(`/api/admin/files/${id}`, {method:"DELETE"});
    await loadState();
    toast("Arquivo excluído.");
  } catch (e) { toast(e.message); }
}
window.removeFile = removeFile;

let editingFileId = null;
function resetFileForm() {
  editingFileId = null;
  $("#file-form").reset();
  $("#file-option").value = "1";
  $("#file-kind").value = "patch";
  $("#file-version").value = "1.0";
  $("#file-modal-eyebrow").textContent = "NOVO ARQUIVO";
  $("#file-modal-title").textContent = "Adicionar arquivo";
  $("#save-file-button").textContent = "Adicionar arquivo";
  $("#file-input").required = true;
  $("#selected-file").textContent = "Nenhum arquivo selecionado.";
  $("#selected-image").textContent = "Sem imagem selecionada.";
  $("#remove-image-row").hidden = true;
}

function editFile(id) {
  const f = state.files.find(x => x.id === id);
  if (!f) return;
  editingFileId = id;
  $("#file-form").reset();
  $("#file-modal-eyebrow").textContent = "EDITAR ARQUIVO";
  $("#file-modal-title").textContent = "Editar arquivo";
  $("#save-file-button").textContent = "Salvar alterações";
  $("#file-input").required = false;
  $("#file-name").value = f.name || "";
  $("#file-description").value = f.description || "";
  $("#file-version").value = f.version || "1.0";
  $("#file-option").value = f.option || "1";
  $("#file-kind").value = f.kind === "avatar" ? "avatar" : "patch";
  $("#file-status").value = f.status || "offline";
  $("#selected-file").textContent = f.filename || "Arquivo atual mantido se nenhum novo for escolhido.";
  $("#selected-image").textContent = f.hasImage ? "Imagem atual mantida se nenhuma nova for escolhida." : "Sem imagem atual.";
  $("#remove-image-row").hidden = !f.hasImage;
  $("#file-modal").classList.add("open");
}
window.editFile = editFile;

async function copyDownload(id) {
  const url = `${location.origin}${apiFileUrl(id)}`;
  try {
    await navigator.clipboard.writeText(url);
    toast("URL de download copiada.");
  } catch {
    toast("Não foi possível copiar automaticamente a URL.");
  }
}
window.copyDownload = copyDownload;

function show(view) {
  $$(".view").forEach(v => v.classList.remove("active"));
  $(`#view-${view}`).classList.add("active");
  $$(".nav-btn").forEach(b => b.classList.toggle("active", b.dataset.view === view));
  const names = {dashboard:"Dashboard",files:"Arquivos",option1:"Opção 1",option2:"Opção 2",credentials:"Credenciais",settings:"Configurações"};
  $("#page-title").textContent = names[view];
  if (view === "credentials") renderCredentials();
}
$$("[data-view]").forEach(b => b.addEventListener("click", () => show(b.dataset.view)));

function openModal(option) {
  $("#file-option").value = option || "1";
  $("#file-modal").classList.add("open");
}
$("#open-add").onclick = () => { resetFileForm(); openModal(); };
$("#open-add-1").onclick = () => { resetFileForm(); openModal("1"); };
$("#open-add-2").onclick = () => { resetFileForm(); openModal("2"); };
$("#close-modal").onclick = () => { $("#file-modal").classList.remove("open"); resetFileForm(); };

$("#file-input").onchange = e => {
  const file = e.target.files[0];
  $("#selected-file").textContent = file ? `${file.name} • ${(file.size / 1024).toFixed(1)} KB` : "Nenhum arquivo selecionado.";
};

$("#image-input").onchange = e => {
  const file = e.target.files[0];
  $("#selected-image").textContent = file ? `${file.name} • ${(file.size / 1024).toFixed(1)} KB` : "Sem imagem selecionada.";
};

$("#file-form").onsubmit = async e => {
  e.preventDefault();
  const file = $("#file-input").files[0];
  if (!editingFileId && !file) { toast("Selecione o arquivo antes de adicionar."); return; }

  const fd = new FormData();
  if (file) fd.append("file", file);
  const image = $("#image-input").files[0];
  if (image) fd.append("image", image);
  fd.append("name", $("#file-name").value.trim());
  fd.append("description", $("#file-description").value.trim());
  fd.append("version", $("#file-version").value.trim());
  fd.append("option", $("#file-option").value);
  fd.append("kind", $("#file-kind").value);
  fd.append("status", $("#file-status").value);
  fd.append("removeImage", $("#remove-image").checked ? "true" : "false");

  try {
    await api(editingFileId ? `/api/admin/files/${editingFileId}` : "/api/admin/files", {
      method:editingFileId ? "PUT" : "POST", body:fd
    });
    const wasEditing = Boolean(editingFileId);
    await loadState();
    $("#file-modal").classList.remove("open");
    resetFileForm();
    toast(wasEditing ? "Arquivo atualizado." : "Arquivo enviado para a Patch API.");
  } catch (e) { toast(e.message); }
};

["search","filter-status","filter-option"].forEach(id => {
  const el = $("#" + id);
  if (el) el.addEventListener("input", render);
});

function maskToken(token) {
  if (!token) return "";
  return token.length <= 12 ? "••••••••••••" : `${token.slice(0,8)}••••••••${token.slice(-6)}`;
}

function renderCredentials() {
  const c = state.credentials;
  if (!c) return;
  $("#api-url").value = c.url || `${location.origin}/api/v1`;
  $("#api-id").value = c.apiId || "";
  $("#api-token").value = c.token || "";
  $("#api-token-mask").textContent = maskToken(c.token);
  $("#credential-created").textContent = c.createdAt ? new Date(c.createdAt).toLocaleString("pt-BR") : "—";
}

async function copyField(id, msg) {
  const value = $(id).value;
  if (!value) return;
  try {
    await navigator.clipboard.writeText(value);
    toast(msg);
  } catch { toast("Não foi possível copiar automaticamente o valor."); }
}

$("#copy-api-url").onclick = () => copyField("#api-url", "URL da API copiada.");
$("#copy-api-id").onclick = () => copyField("#api-id", "ID da API copiado.");
$("#copy-api-token").onclick = () => copyField("#api-token", "Token copiado.");

$("#save-credentials").onclick = async () => {
  try {
    const url = $("#api-url").value.trim();
    const data = await api("/api/admin/credentials", {
      method:"PATCH",
      body:JSON.stringify({url})
    });
    state.credentials = data.credentials;
    renderCredentials();
    toast("URL da API salva.");
  } catch (e) { toast(e.message); }
};

$("#generate-token").onclick = async () => {
  const ok = await askConfirmation(
    "Gerar novo token",
    "O token atual deixará de funcionar imediatamente. Deseja realmente gerar um novo token?",
    "Gerar token",
    true
  );
  if (!ok) return;
  try {
    const data = await api("/api/admin/credentials/regenerate", {method:"POST"});
    state.credentials = data.credentials;
    renderCredentials();
    toast("Novo token gerado. O anterior foi invalidado.");
  } catch (e) { toast(e.message); }
};

$("#show-token").onclick = () => {
  const input = $("#api-token");
  input.type = input.type === "password" ? "text" : "password";
  $("#show-token").textContent = input.type === "password" ? "Mostrar" : "Ocultar";
};

loadState().catch(e => {
  toast("Não foi possível conectar ao servidor.");
  console.error(e);
});
