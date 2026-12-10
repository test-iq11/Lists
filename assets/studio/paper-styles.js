"use strict";

const paperStyles = new Map();
const styleGroups = ["الأنماط", "الأساليب", "الترويسة"];
let activeStyleGroup = 0;

function cssColor(value) {
  if (!Number.isSafeInteger(value) || value <= 0) return "transparent";
  const hex = value.toString(16).padStart(8, "0");
  return "#" + hex.slice(2) + hex.slice(0, 2);
}

function addPaperStyles(catalog) {
  for (const style of catalog) {
    if (/^style-\d{2}$/.test(style.id)) paperStyles.set(style.id, style);
  }
}

function themeFor(list) {
  return paperStyles.get(list?.paperStyle);
}

function themeRole(column) {
  if (column.key === "sequence") return 0;
  if (column.key === "name") return 2;
  const label = column.label.trim().replace(/ـ/g, "");
  if (column.key === "numeric-grade" || /^رقم[اً]*$/.test(label)) return 3;
  if (column.key === "written-grade" || /^(كتابة|كتابتا|كتابه)$/.test(label)) return 4;
  if (column.key === "note" || /ملاحظ/.test(label)) return 5;
  return 1;
}

function headerRole(column) {
  const role = themeRole(column);
  return role === 3 ? "grade-number" : role === 4 ? "grade-word" : "";
}

function artStyles(style) {
  if (!style) return "";
  const variables = {
    "--paper-bg": style.sheet,
    "--paper-ink": style.ink,
    "--paper-bism": style.bism,
    "--paper-accent": style.accent,
    "--paper-frame": style.frame,
    "--paper-seal": style.seal,
    "--paper-grid": style.grid,
    "--paper-meta-rule": style.metaRule,
    "--paper-meta0": style.meta[0][0],
    "--paper-meta1": style.meta[1][0],
    "--paper-meta2": style.meta[2][0],
    "--paper-meta-ink0": style.meta[0][1],
    "--paper-meta-ink1": style.meta[1][1],
    "--paper-meta-ink2": style.meta[2][1],
    "--paper-th": style.header[0][0],
    "--paper-th-ink": style.header[0][1],
    "--paper-degree": style.header[1][0],
    "--paper-degree-ink": style.header[1][1],
    "--paper-number": style.header[2][0],
    "--paper-number-ink": style.header[2][1],
    "--paper-word": style.header[3][0],
    "--paper-word-ink": style.header[3][1],
    "--paper-stats": style.statBase || style.stats[0][0],
    "--paper-stats-ink": style.stats[0][1]
  };
  return "--paper-art:url(../paper_themes/" + style.id + ".png);" +
    Object.entries(variables).map(([name, value]) => name + ":" + cssColor(value) + ";").join("");
}

function rowStyles(style, column, row) {
  if (!style) return "";
  const [background, ink, rule] = style.rows[row % style.rows.length][themeRole(column)];
  return ' style="--paper-cell:' + cssColor(background) +
    ';--paper-cell-ink:' + cssColor(ink) + ';--paper-rule:' + cssColor(rule) + '"';
}

function paperArt(style) {
  return !style ? "" :
    '<div class="paper-decoration" aria-hidden="true"><i class="theme-top"></i><i class="theme-bottom"></i></div>';
}

function styleTabs() {
  return '<div class="styles-tabs" role="tablist" aria-label="مجموعات تصاميم الورقة">' +
    styleGroups.map((label, index) => '<button type="button" data-style-group="' + index +
      '" role="tab" aria-selected="' + (index === activeStyleGroup) + '">' + label + '</button>').join("") + '</div>';
}

function styleGallery(list) {
  const choices = Array.from(paperStyles.values()).filter(style => style.group === activeStyleGroup);
  return styleTabs() + '<div class="styles-grid" role="tabpanel">' +
    choices.map(style =>
      '<button type="button" class="design-tile" data-paper-style="' + style.id + '" aria-pressed="' +
      String(list.paperStyle === style.id) + '"><span class="page-thumb style-thumb" style="' + artStyles(style) +
      '" aria-hidden="true"><i class="theme-top"></i><i class="theme-grid"></i><i class="theme-bottom"></i></span><strong>' +
      escapeHtml(style.name) + '</strong></button>'
    ).join("") + '</div><div class="styles-footer"><label><input type="checkbox" id="style-all" ' +
    (window.qawaemiStyleForAll ? 'checked' : '') + '> تطبيق على جميع القوائم</label>' +
    '<button type="button" data-paper-style="" class="btn subtle">استعادة اللون الأصلي</button></div>';
}

function templateHeaderRows(source, fields) {
  if (!source || !fields.some(field => Number.isInteger(field.sourceIndex))) return null;
  const rows = Array.from({length:source.depth}, (_, y) => fields.map((field, index) => {
    if (Number.isInteger(field.sourceIndex)) {
      return source.cells.find(cell => field.sourceIndex >= cell.x &&
        field.sourceIndex < cell.x + cell.span && y >= cell.y && y < cell.y + cell.rs);
    }
    const before = fields.slice(0, index).findLast(item => Number.isInteger(item.sourceIndex));
    const after = fields.slice(index + 1).find(item => Number.isInteger(item.sourceIndex));
    if (!before || !after) return undefined;
    return source.cells.find(cell => before.sourceIndex >= cell.x &&
      after.sourceIndex < cell.x + cell.span && before.sourceIndex < after.sourceIndex &&
      y >= cell.y && y < cell.y + cell.rs && cell.span > 1 &&
      cell.y + cell.rs < source.depth);
  }));
  const custom = fields.map(field => ({label:field.label, dir:""}));
  for (const row of rows) {
    for (let x = 0; x < fields.length; x += 1) row[x] ??= custom[x];
  }
  const used = rows.map(row => row.map(() => false));
  return rows.map((row, y) => {
    let html = "<tr>";
    for (let x = 0; x < row.length; x += 1) {
      if (used[y][x]) continue;
      const cell = row[x];
      let width = 1, height = 1;
      while (row[x + width] === cell && !used[y][x + width]) width += 1;
      while (y + height < rows.length &&
        row.slice(x, x + width).every((_, i) => rows[y + height][x + i] === cell && !used[y + height][x + i])) height += 1;
      for (let dy = 0; dy < height; dy += 1) {
        for (let dx = 0; dx < width; dx += 1) used[y + dy][x + dx] = true;
      }
      const field = fields[x];
      const label = width === 1 && !cell.span ? field.label :
        cell.span === 1 && cell.y + cell.rs === source.depth ? field.label : cell.label;
      const classes = [width > 1 && /درجة|مجموع/.test(label) ? "grade-group" : headerRole(field),
        cell.dir ? "vertical" : ""].filter(Boolean).join(" ");
      const text = escapeHtml(displayCode(label));
      html += '<th class="' + classes + '" colspan="' + width + '" rowspan="' + height +
        '" scope="' + (width > 1 ? "colgroup" : "col") + '">' +
        (cell.dir ? '<span class="' + (cell.dir === "tbRl" ? "reverse" : "") + '">' + text + '</span>' : text) + '</th>';
    }
    return html + "</tr>";
  }).join("");
}

function paperIdentifiers(entries) {
  return '<div class="paper-identifiers">' + entries.map(([label, value, isDate]) =>
    '<div class="paper-field"><span>' + label + '</span><span>' +
    (isDate ? '<bdi>' + escapeHtml(value) + '</bdi>' : escapeHtml(value)) + '</span></div>'
  ).join("") + '</div>';
}

function setupStudio() {
  if (window.QawaemiApp) {
    document.documentElement.classList.add("native-loading");
    return;
  }
  fetch("../paper_themes/catalog.json")
    .then(response => response.ok ? response.json() : [])
    .then(addPaperStyles)
    .catch(() => {});
}

window.qawaemiStart = function (payload) {
  const data = JSON.parse(payload);
  addPaperStyles(JSON.parse(data.catalog));
  if (Array.isArray(data.draft?.lists) && data.draft.lists.length) {
    const draft = data.draft;
    const cleanLists = draft.lists.filter(list =>
      list && Object.hasOwn(designs, list.design) && Array.isArray(list.students)
    ).map(list => ({
      ...list,
      title: String(list.title ?? ""),
      grade: String(list.grade ?? ""),
      section: String(list.section ?? ""),
      alignment: ["design","start","center","end"].includes(list.alignment) ? list.alignment : "design",
      density: ["compact","standard","spacious"].includes(list.density) ? list.density : "standard"
    }));
    if (cleanLists.length) state.lists = cleanLists;
    state.selected = String(draft.selected ?? "");
    state.orientation = draft.orientation === "landscape" ? "landscape" : "portrait";
    state.size = draft.size === "A3" ? "A3" : "A4";
    state.copies = integer(draft.copies, 1, 9, 1);
  }
  document.documentElement.classList.remove("native-loading");
  pageIndex = 0;
  render();
};

window.qawaemiAfterPrint = function () {
  printJob = undefined;
  $("print-root").replaceChildren();
};
