const { createHighlighter } = require('shiki');
const fs = require('fs');

async function main() {
  const srcFile = process.argv[2];
  const themeJsonPath = process.argv[3];
  const fontSize = process.argv[4] || '14';
  const fontWeight = process.argv[5] || '400';
  const b64FilePath = process.argv[6];
  const outputSvg = process.argv[7] || 'output.svg';

  function stripJsonc(s) {
    let out = '', i = 0;
    while (i < s.length) {
      if (s[i] === '"') {
        out += s[i++];
        while (i < s.length && s[i] !== '"') { if (s[i] === '\\') { out += s[i++]; } if (i < s.length) out += s[i++]; }
        if (i < s.length) out += s[i++];
      } else if (s[i] === '/' && s[i + 1] === '/') {
        while (i < s.length && s[i] !== '\n') i++;
      } else if (s[i] === '/' && s[i + 1] === '*') {
        i += 2; while (i < s.length - 1 && !(s[i] === '*' && s[i + 1] === '/')) i++; i += 2;
      } else {
        out += s[i++];
      }
    }
    return out.replace(/,\s*([}\]])/g, '$1');
  }
  const code = fs.readFileSync(srcFile, 'utf-8');
  const themeData = JSON.parse(stripJsonc(fs.readFileSync(themeJsonPath, 'utf-8')));
  const fontB64 = fs.readFileSync(b64FilePath, 'utf-8').trim();

  const themeName = themeData.name || 'custom-theme';
  const customTheme = {
    name: themeName,
    type: themeData.type || 'dark',
    colors: themeData.colors || {},
    tokenColors: themeData.tokenColors || [],
  };

  const defaultRainbow = ['#ffd700', '#da70d6', '#179fff', '#ff6b6b', '#a3c679', '#c792ea'];
  const bracketColors = [];
  const hasAnyBracket = customTheme.colors && customTheme.colors['editorBracketHighlight.foreground1'];
  for (let i = 1; i <= 6; i++) {
    const v = customTheme.colors && customTheme.colors[`editorBracketHighlight.foreground${i}`];
    bracketColors.push(v || (hasAnyBracket ? null : defaultRainbow[i - 1]));
  }

  const highlighter = await createHighlighter({ themes: [customTheme], langs: ['cpp'] });
  const tokens = highlighter.codeToTokens(code, { lang: 'cpp', theme: themeName }).tokens;

  const bgColor = (customTheme.colors && customTheme.colors['editor.background']) || '#1e1e1e';
  const fgColor = (customTheme.colors && customTheme.colors['editor.foreground']) || '#d4d4d4';

  let bracketDepth = 0;
  const openBrackets = new Set(['(', '[', '{']);
  const closeBrackets = new Set([')', ']', '}']);

  function esc(s) {
    return s.replace(/&/g, '&amp;').replace(/</g, '&lt;').replace(/>/g, '&gt;').replace(/"/g, '&quot;').replace(/'/g, '&apos;');
  }

  function bracketColor() {
    return bracketColors[bracketDepth % 6] || null;
  }

  function renderToken(token) {
    const color = token.color || fgColor;
    let html = '';
    for (const ch of token.content) {
      if (openBrackets.has(ch)) {
        const bc = bracketColor();
        bracketDepth++;
        html += bc
          ? `<span style="color:${esc(bc)}">${esc(ch)}</span>`
          : `<span style="color:${esc(color)}">${esc(ch)}</span>`;
      } else if (closeBrackets.has(ch)) {
        bracketDepth = Math.max(0, bracketDepth - 1);
        const bc = bracketColor();
        html += bc
          ? `<span style="color:${esc(bc)}">${esc(ch)}</span>`
          : `<span style="color:${esc(color)}">${esc(ch)}</span>`;
      } else {
        html += `<span style="color:${esc(color)}">${esc(ch)}</span>`;
      }
    }
    return html;
  }

  let codeHtml = '';
  for (let i = 0; i < tokens.length; i++) {
    for (const token of tokens[i]) {
      codeHtml += renderToken(token);
    }
    if (i < tokens.length - 1) codeHtml += '\n';
  }

  const lines = code.split('\n');
  const lineCount = lines.length;
  const maxCols = Math.max(...lines.map(l => {
    let col = 0;
    for (const ch of l) {
      col += ch === '\t' ? 4 : (ch.charCodeAt(0) > 0x7F ? 2 : 1);
    }
    return col;
  }));
  const fw = parseFloat(fontSize);
  const svgWidth = Math.max(maxCols * fw * 0.6 + 60, 400);
  const svgHeight = Math.max(lineCount * fw * 1.5 + 40, 100);

  const svg = `<?xml version="1.0" encoding="UTF-8"?>
<svg xmlns="http://www.w3.org/2000/svg" width="${svgWidth}" height="${svgHeight}" viewBox="0 0 ${svgWidth} ${svgHeight}" style="background-color:${esc(bgColor)}">
<defs>
<style type="text/css">
@font-face {
  font-family: 'EmbeddedFont';
  src: url("data:font/ttf;base64,${fontB64}") format("truetype");
  font-weight: ${fontWeight};
  font-style: normal;
}
</style>
</defs>
<rect width="100%" height="100%" fill="${esc(bgColor)}"/>
<foreignObject x="20" y="10" width="${svgWidth - 40}" height="${svgHeight - 20}">
<div xmlns="http://www.w3.org/1999/xhtml" style="font-family:'EmbeddedFont',monospace;font-size:${fontSize}px;font-weight:${fontWeight};color:${esc(fgColor)};background-color:${esc(bgColor)};white-space:pre;tab-size:4;line-height:1.5;margin:0;padding:0;">
${codeHtml}</div>
</foreignObject>
</svg>`;

  fs.writeFileSync(outputSvg, svg, 'utf-8');
  console.log('SVG generated: ' + outputSvg);
}

main().catch(err => { console.error(err); process.exit(1); });
