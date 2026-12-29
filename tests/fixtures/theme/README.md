# Theme comparison

Start the isolated TypeScript preview from Fish (installed Sonokai, statuscol,
TypeScript parser and queries required):

```fish
kitty -o font_size=12.0 -o 'modify_font=cell_height 120%' nvim -n -i NONE -u NONE -c "luafile $HOME/.config/nvim/tests/theme-preview.lua"
```

`1` and `3` select baseline and candidate. `l` and `h` simulate light and dark.
`b` removes/restores the closing brace on line 20 of `inbox.ts` in memory.
`Space dw` toggles warning text in candidate; `Space dd` toggles all diagnostics.
`q` closes the preview. Keep the same viewport and cursor when comparing.

The buffer uses real TypeScript Tree-sitter highlighting and the normal theme,
diagnostic settings and status column. Diagnostics are synthetic: expect two
errors after `b`, one formatting warning and a hint. Only errors should have
underlines and inline text by default in candidate. Turning on warning text
must not restore warning underlines or hint text. No LSP or formatter is run.

`baseline-dark.txt` and `baseline-light.txt` are pre-refactor references from
`e8834cb3cdae861e849811906731210b57da91f4`, Neovim 0.12.4, Sonokai
`b023c5280b16fe2366f5e779d8d2756b3e5ee9c3`. Each was captured in a fresh
headless process with the matching `background` and isolated `current_theme`
input. They include direct links, resolved GUI attributes, selected plugin
groups, Sonokai's lualine palette and editor settings, not screenshots or
proof that the plugins' complete UI works. Do not refresh them from candidate.

```fish
nvim -n --headless -u NONE -i NONE -l ~/.config/nvim/tests/theme-preview-check.lua
```

## Syntax samples

Compare these as Markdown injections or as standalone snippets with their
respective filetypes. Compare the same provider state in both profiles:
semantic tokens from a real project can override Tree-sitter. The samples
are for reading, not an application to build. `inbox.ts` covers types,
collections, nested braces, optional chaining, regular expressions and async I/O.

### JavaScript, JSX and TSX

Distinguish browser globals, strings, property access, component tags, props,
fragments, generic parameters, expressions and punctuation.

```javascript
const button = document.querySelector('[data-count]')
button?.addEventListener('click', () => {
  const count = Number(button.dataset.count ?? 0) + 1
  button.textContent = `Read ${count} messages`
})
```

```jsx
export const Card = ({ label, children }) => (
  <><strong>{label}</strong><section>{children}</section></>
)
```

```tsx
type Item = { id: string; title: string }
export function List<T extends Item>({ items }: { items: T[] }) {
  return <ul>{items.map(item => <li key={item.id}>{item.title}</li>)}</ul>
}
```

### Vue, HTML, CSS and SCSS

Check boundaries between embedded languages, directives, event names, tags,
attributes, entities, variables, selectors, units and nested rules.

```vue
<template>
  <button v-if="count" :title="label" @click="count--">{{ count }}</button>
</template>
<script setup lang="ts">
import { ref } from 'vue'
const count = ref<number>(3)
const label = 'Unread'
</script>
<style scoped>
button:hover { color: var(--accent); }
</style>
```

```html
<article lang="en" data-id="17">
  <a href="/inbox?q=red&amp;sort=recent">Inbox &amp; mentions</a>
</article>
```

```css
:root { --accent: #0284c7; }
article[data-id] > a:focus-visible { outline: 2px solid var(--accent); }
```

```scss
$gap: 0.5rem;
.card {
  padding: $gap;
  &__title { margin-block: $gap * 2; }
}
```

### Rust, Python, PHP and C

Check attributes, lifetimes, macros, types, decorators, interpolation,
doc comments, method calls, preprocessor lines and pointer syntax.

```rust
#[derive(Debug)]
struct Note<'a> { title: &'a str }
fn describe(note: &Note<'_>) -> String {
    format!("Title: {}", note.title)
}
```

```python
from dataclasses import dataclass

@dataclass
class Note:
    title: str

    def label(self) -> str:
        return f"Title: {self.title.strip()}"
```

```php
<?php
/** @param list<string> $titles */
function first(array $titles): string {
    return trim($titles[0] ?? 'Untitled');
}
```

```c
#include <stddef.h>
size_t count(const char *text) {
    const char *end = text;
    while (*end) ++end;
    return (size_t)(end - text);
}
```
