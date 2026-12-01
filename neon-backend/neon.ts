import { defineConfig } from '@neon/config/v1';

/**
 * Neon Functions config — `neon deploy` isi file ko padhta hai.
 * Slug (`api`) permanent hai; badalna ho to naya function banega.
 */
export default defineConfig({
  functions: {
    api: {
      name: 'RGT Smart Choice API',
      source: './src/index.ts',
    },
  },
});
