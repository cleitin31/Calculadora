
const express = require("express");
const multer = require("multer");
const crypto = require("crypto");
const fs = require("fs");
const path = require("path");

const app = express();
const PORT = Number(process.env.PORT || 8080);
const ROOT = __dirname;

// Railway Volumes are exposed through RAILWAY_VOLUME_MOUNT_PATH.
// Mount the project's persistent volume at /app/persist so both the
// database and uploaded files survive deploys/restarts.
const PERSIST_ROOT = process.env.NYVERXS_PERSIST_DIR || process.env.RAILWAY_VOLUME_MOUNT_PATH || ROOT;
const DATA_DIR = path.join(PERSIST_ROOT, "data");
const STORAGE_DIR = path.join(PERSIST_ROOT, "storage");
const DB_FILE = path.join(DATA_DIR, "db.json");
const LEGACY_DATA_DIR = path.join(ROOT, "data");
const LEGACY_STORAGE_DIR = path.join(ROOT, "storage");

const ADMIN_USER = process.env.ADMIN_USER || "admin";
const ADMIN_PASSWORD = process.env.ADMIN_PASSWORD || "nyverxs";
const ADMIN_SESSION_COOKIE = "nyv_admin_session";
const adminSessions = new Set();

function getSessionId(req) {
  const raw = String(req.headers.cookie || "");
  const match = raw.match(new RegExp("(?:^|;\\s*)" + ADMIN_SESSION_COOKIE + "=([^;]+)"));
  return match ? decodeURIComponent(match[1]) : "";
}

function requireAdmin(req, res, next) {
  const session = getSessionId(req);
  if (!session || !adminSessions.has(session)) {
    if (req.path.startsWith("/api/")) return res.status(401).json({error:"Login administrativo necessário."});
    return res.redirect("/login.html");
  }
  next();
}

fs.mkdirSync(DATA_DIR, {recursive:true});
fs.mkdirSync(STORAGE_DIR, {recursive:true});

function token() {
  return "nyv_live_" + crypto.randomBytes(32).toString("base64url");
}
function apiId() {
  return "nyv_api_" + crypto.randomBytes(10).toString("hex");
}
function id() {
  return crypto.randomUUID();
}

function defaultApiUrl() {
  const explicit = String(process.env.PUBLIC_API_URL || "").trim().replace(/\/+$/, "");
  if (explicit) return explicit.endsWith("/api/v1") ? explicit : `${explicit}/api/v1`;

  const railwayDomain = String(process.env.RAILWAY_PUBLIC_DOMAIN || "").trim();
  if (railwayDomain) return `https://${railwayDomain}/api/v1`;

  return `http://localhost:${PORT}/api/v1`;
}

function migrateLegacyState() {
  if (PERSIST_ROOT === ROOT) return;

  fs.mkdirSync(DATA_DIR, {recursive:true});
  fs.mkdirSync(STORAGE_DIR, {recursive:true});

  // On the first run with a new volume, preserve any state that still
  // exists in the old ephemeral paths without overwriting persistent data.
  if (!fs.existsSync(DB_FILE) && fs.existsSync(path.join(LEGACY_DATA_DIR, "db.json"))) {
    fs.copyFileSync(path.join(LEGACY_DATA_DIR, "db.json"), DB_FILE);
  }

  if (fs.existsSync(LEGACY_STORAGE_DIR)) {
    for (const name of fs.readdirSync(LEGACY_STORAGE_DIR)) {
      const source = path.join(LEGACY_STORAGE_DIR, name);
      const target = path.join(STORAGE_DIR, name);
      if (fs.statSync(source).isFile() && !fs.existsSync(target)) {
        fs.copyFileSync(source, target);
      }
    }
  }
}

migrateLegacyState();

function loadDb() {
  if (!fs.existsSync(DB_FILE)) {
    const db = {
      credentials: {
        apiId: apiId(),
        token: token(),
        url: defaultApiUrl(),
        createdAt: new Date().toISOString()
      },
      files: [
        {id:id(),name:"Aim Drag",description:"Arquivo de demonstração",version:"1.0",option:"1",status:"offline",filename:"aim-drag.3105",storedFilename:null,createdAt:new Date().toISOString()},
        {id:id(),name:"Aim Neck",description:"Arquivo de demonstração",version:"1.0",option:"1",status:"offline",filename:"aim-neck.3105",storedFilename:null,createdAt:new Date().toISOString()},
        {id:id(),name:"Antenna",description:"Arquivo de demonstração",version:"1.0",option:"1",status:"offline",filename:"antenna.3105",storedFilename:null,createdAt:new Date().toISOString()},
        {id:id(),name:"144 FPS",description:"Arquivo de demonstração",version:"1.0",option:"2",status:"offline",filename:"144-fps.3105",storedFilename:null,createdAt:new Date().toISOString()},
        {id:id(),name:"Aim Body",description:"Arquivo de demonstração",version:"1.0",option:"2",status:"offline",filename:"aim-body.3105",storedFilename:null,createdAt:new Date().toISOString()},
        {id:id(),name:"Aim Chest",description:"Arquivo de demonstração",version:"1.0",option:"2",status:"offline",filename:"aim-chest.3105",storedFilename:null,createdAt:new Date().toISOString()},
        {id:id(),name:"Magic",description:"Arquivo de demonstração",version:"1.0",option:"1",status:"offline",filename:"magic.3105",storedFilename:null,createdAt:new Date().toISOString()}
      ]
    };
    fs.writeFileSync(DB_FILE, JSON.stringify(db,null,2));
    return db;
  }
  return JSON.parse(fs.readFileSync(DB_FILE,"utf8"));
}
function saveDb(db) {
  const tmp = `${DB_FILE}.${process.pid}.${crypto.randomBytes(6).toString("hex")}.tmp`;
  fs.writeFileSync(tmp, JSON.stringify(db,null,2), "utf8");
  fs.renameSync(tmp, DB_FILE);
}
function normalizedFileKind(kind, filename) {
  if (path.extname(String(filename || "")).toLowerCase() === ".3105") return "patch";
  return kind === "avatar" ? "avatar" : "patch";
}
function publicFile(f) {
  const apiBase = String(db?.credentials?.url || defaultApiUrl()).replace(/\/+$/, "");
  return {
    id:f.id,name:f.name,description:f.description,version:f.version,
    option:f.option,status:f.status,filename:f.filename,kind:normalizedFileKind(f.kind, f.filename),
    hasFile:Boolean(f.storedFilename),
    imageUrl:f.storedImage ? `${apiBase}/files/${f.id}/image` : null,
    hasImage:Boolean(f.storedImage),createdAt:f.createdAt,
    downloadUrl:f.status==="online" && f.storedFilename ? `${apiBase}/files/${f.id}/download` : null
  };
}
function requireToken(req,res,next) {
  const auth = req.get("authorization") || "";
  const supplied = auth.startsWith("Bearer ") ? auth.slice(7).trim() : "";
  const db = loadDb();
  if (!supplied || supplied !== db.credentials.token) return res.status(401).json({error:"Token inválido ou ausente."});
  next();
}

let db = loadDb();
app.disable("x-powered-by");
app.use(express.json({limit:"1mb"}));

const upload = multer({
  dest: STORAGE_DIR,
  limits: {fileSize: 1024 * 1024 * 1024, files: 2}
});


app.post("/api/auth/login", (req,res) => {
  const user = String(req.body?.user || "");
  const password = String(req.body?.password || "");
  if (user !== ADMIN_USER || password !== ADMIN_PASSWORD) {
    return res.status(401).json({error:"Usuário ou senha inválidos."});
  }

  const session = crypto.randomBytes(32).toString("hex");
  adminSessions.add(session);
  res.setHeader("Set-Cookie", `${ADMIN_SESSION_COOKIE}=${encodeURIComponent(session)}; HttpOnly; Path=/; SameSite=Lax; Max-Age=28800${process.env.NODE_ENV === "production" ? "; Secure" : ""}`);
  res.json({ok:true});
});

app.post("/api/auth/logout", (req,res) => {
  const session = getSessionId(req);
  if (session) adminSessions.delete(session);
  res.setHeader("Set-Cookie", `${ADMIN_SESSION_COOKIE}=; HttpOnly; Path=/; SameSite=Lax; Max-Age=0${process.env.NODE_ENV === "production" ? "; Secure" : ""}`);
  res.json({ok:true});
});

app.get("/api/auth/session", (req,res) => {
  res.json({authenticated:Boolean(getSessionId(req) && adminSessions.has(getSessionId(req)))});
});

app.get("/api/v1/health", (req,res) => res.json({ok:true,service:"NYVERXS Patch API",version:"1.0"}));

app.get("/api/v1/catalog", requireToken, (req,res) => {
  db = loadDb();
  // Online and offline entries remain visible to the app; hidden entries do not.
  // Only online entries receive a usable download URL.
  const files = db.files
    .filter(f => f.status === "online" || f.status === "offline")
    .map(publicFile);
  res.json({
    ok:true,
    apiId:db.credentials.apiId,
    version:"1.0",
    options:{
      "1":files.filter(f=>f.option==="1"),
      "2":files.filter(f=>f.option==="2")
    },
    files
  });
});

app.get("/api/v1/files/:id/image", requireToken, (req,res) => {
  db = loadDb();
  const f = db.files.find(x=>x.id===req.params.id);
  if (!f?.storedImage) return res.status(404).json({error:"Imagem não encontrada."});
  const full = path.join(STORAGE_DIR, f.storedImage);
  if (!fs.existsSync(full)) return res.status(404).json({error:"Imagem física não encontrada."});
  res.setHeader("Cache-Control", "private, max-age=300");
  if (f.imageMimeType) res.type(f.imageMimeType);
  res.sendFile(full);
});

app.get("/api/v1/files/:id/download", requireToken, (req,res) => {
  db = loadDb();
  const f = db.files.find(x=>x.id===req.params.id);
  if (!f || f.status !== "online" || !f.storedFilename) return res.status(404).json({error:"Arquivo não disponível."});
  const full = path.join(STORAGE_DIR, f.storedFilename);
  if (!fs.existsSync(full)) return res.status(404).json({error:"Arquivo físico não encontrado."});
  res.download(full, f.filename);
});

app.use("/api/admin", requireAdmin);

app.get("/api/admin/files/:id/image", (req,res) => {
  db = loadDb();
  const f = db.files.find(x=>x.id===req.params.id);
  if (!f?.storedImage) return res.status(404).end();
  const full = path.join(STORAGE_DIR, f.storedImage);
  if (!fs.existsSync(full)) return res.status(404).end();
  if (f.imageMimeType) res.type(f.imageMimeType);
  res.sendFile(full);
});

app.get("/api/admin/state", (req,res) => {
  db = loadDb();
  if (process.env.RAILWAY_PUBLIC_DOMAIN && /^https?:\/\/localhost(?::\d+)?\/api\/v1$/i.test(db.credentials.url || "")) {
    db.credentials.url = defaultApiUrl();
    saveDb(db);
  }
  res.json({
    files:db.files.map(publicFile),
    credentials:{
      apiId:db.credentials.apiId,
      token:db.credentials.token,
      url:db.credentials.url,
      createdAt:db.credentials.createdAt
    }
  });
});

app.patch("/api/admin/credentials", (req,res) => {
  db = loadDb();
  const url = String(req.body?.url || "").trim();
  if (url) db.credentials.url = url.replace(/\/+$/,"");
  saveDb(db);
  res.json({ok:true,credentials:db.credentials});
});

app.post("/api/admin/credentials/regenerate", (req,res) => {
  db = loadDb();
  db.credentials.token = token();
  db.credentials.createdAt = new Date().toISOString();
  saveDb(db);
  res.json({ok:true,credentials:db.credentials});
});

const uploadFields = upload.fields([{name:"file",maxCount:1},{name:"image",maxCount:1}]);
function uploadedFile(req, field) { return req.files?.[field]?.[0] || null; }
function removeStoredFile(filename) {
  if (!filename) return;
  const full = path.join(STORAGE_DIR, filename);
  if (fs.existsSync(full)) fs.unlinkSync(full);
}
function validImage(file) {
  return !file || (
    file.size <= 8 * 1024 * 1024
    && ["image/png","image/jpeg","image/webp","image/gif"].includes(file.mimetype)
  );
}

app.post("/api/admin/files", uploadFields, (req,res) => {
  db = loadDb();
  const file = uploadedFile(req, "file");
  const image = uploadedFile(req, "image");
  if (!file) {
    removeStoredFile(image?.filename);
    return res.status(400).json({error:"Arquivo não enviado."});
  }
  if (!validImage(image)) {
    removeStoredFile(file.filename);
    removeStoredFile(image.filename);
    return res.status(400).json({error:"A imagem deve ser PNG, JPEG, WEBP ou GIF e ter no máximo 8 MB."});
  }
  const option = req.body.option === "2" ? "2" : "1";
  const status = ["online","offline","hidden"].includes(req.body.status) ? req.body.status : "offline";
  const item = {
    id:id(),
    name:String(req.body.name || path.parse(file.originalname).name).trim(),
    description:String(req.body.description || "").trim(),
    version:String(req.body.version || "1.0").trim(),
    option,status,
    kind:normalizedFileKind(req.body.kind, file.originalname),
    filename:file.originalname,
    storedFilename:file.filename,
    storedImage:image?.filename || null,
    imageMimeType:image?.mimetype || null,
    createdAt:new Date().toISOString()
  };
  db.files.push(item);
  saveDb(db);
  res.status(201).json({ok:true,file:publicFile(item)});
});

app.put("/api/admin/files/:id", uploadFields, (req,res) => {
  db = loadDb();
  const f = db.files.find(x=>x.id===req.params.id);
  const file = uploadedFile(req, "file");
  const image = uploadedFile(req, "image");
  if (!f) {
    removeStoredFile(file?.filename);
    removeStoredFile(image?.filename);
    return res.status(404).json({error:"Arquivo não encontrado."});
  }
  if (!validImage(image)) {
    removeStoredFile(file?.filename);
    removeStoredFile(image?.filename);
    return res.status(400).json({error:"A imagem deve ser PNG, JPEG, WEBP ou GIF e ter no máximo 8 MB."});
  }
  f.name = String(req.body.name || f.name).trim();
  f.description = String(req.body.description ?? f.description ?? "").trim();
  f.version = String(req.body.version || f.version || "1.0").trim();
  f.option = req.body.option === "2" ? "2" : "1";
  f.kind = normalizedFileKind(req.body.kind, file?.originalname || f.filename);
  if (["online","offline","hidden"].includes(req.body.status)) f.status = req.body.status;
  if (file) {
    removeStoredFile(f.storedFilename);
    f.filename = file.originalname;
    f.storedFilename = file.filename;
  }
  if (image) {
    removeStoredFile(f.storedImage);
    f.storedImage = image.filename;
    f.imageMimeType = image.mimetype;
  } else if (req.body.removeImage === "true") {
    removeStoredFile(f.storedImage);
    f.storedImage = null;
    f.imageMimeType = null;
  }
  saveDb(db);
  res.json({ok:true,file:publicFile(f)});
});

app.patch("/api/admin/files/:id/status", (req,res) => {
  db = loadDb();
  const f = db.files.find(x=>x.id===req.params.id);
  if (!f) return res.status(404).json({error:"Arquivo não encontrado."});
  if (!["online","offline","hidden"].includes(req.body?.status)) return res.status(400).json({error:"Status inválido."});
  f.status = req.body.status;
  saveDb(db);
  res.json({ok:true,file:publicFile(f)});
});

app.delete("/api/admin/files/:id", (req,res) => {
  db = loadDb();
  const index = db.files.findIndex(x=>x.id===req.params.id);
  if (index < 0) return res.status(404).json({error:"Arquivo não encontrado."});
  const f = db.files[index];
  removeStoredFile(f.storedFilename);
  removeStoredFile(f.storedImage);
  db.files.splice(index,1);
  saveDb(db);
  res.json({ok:true});
});


app.get("/", requireAdmin, (req,res) => res.sendFile(path.join(ROOT, "index.html")));
app.get("/index.html", requireAdmin, (req,res) => res.sendFile(path.join(ROOT, "index.html")));
app.use("/css", express.static(path.join(ROOT, "css")));
app.use("/js", express.static(path.join(ROOT, "js")));
app.use("/login.html", express.static(path.join(ROOT, "login.html")));


app.listen(PORT, () => {
  db = loadDb();
  console.log(`NYVERXS Patch Control: http://localhost:${PORT}`);
  console.log(`Patch API: ${db.credentials.url}`);
});
