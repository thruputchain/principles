// Checks review.yaml before Milo reads it. Milo validates the file with the same rules
// (groundhogchain/milothemarmot, src/principles.ts); change both together.
import { readFileSync } from 'node:fs';
import { parse } from 'yaml';
import { z } from 'zod';

const slug = z.string().regex(/^[a-z0-9]+(-[a-z0-9]+)*$/, 'use lowercase words joined by hyphens');
const text = (max: number) => z.string().trim().min(1).max(max);

const principle = z.strictObject({
  id: slug,
  languages: z.array(slug).min(1).optional(),
  rule: text(2000),
  except: text(2000).optional(),
  example: text(2000).optional(),
});

const schema = z
  .strictObject({
    repos: z.array(z.string().regex(/^[\w.-]+\/[\w.-]+$/, 'use owner/name')),
    model: text(100),
    languages: z.record(slug, z.array(z.string().regex(/^\.[\w.]+$/, 'use .ext')).min(1)),
    conduct: text(4000),
    passes: z
      .array(
        z.strictObject({
          id: slug,
          focus: text(1000),
          model: text(100).optional(),
          principles: z.array(principle).min(1),
        }),
      )
      .min(1),
  })
  .superRefine((file, ctx) => {
    const seen = new Set<string>();
    for (const [p, pass] of file.passes.entries()) {
      if (seen.has(pass.id))
        ctx.addIssue({ code: 'custom', path: ['passes', p, 'id'], message: `${pass.id} is used twice` });
      seen.add(pass.id);
      for (const [i, rule] of pass.principles.entries()) {
        const path = ['passes', p, 'principles', i];
        if (seen.has(rule.id))
          ctx.addIssue({ code: 'custom', path: [...path, 'id'], message: `${rule.id} is used twice` });
        seen.add(rule.id);
        for (const language of rule.languages ?? [])
          if (!(language in file.languages))
            ctx.addIssue({
              code: 'custom',
              path: [...path, 'languages'],
              message: `${language} is not under languages`,
            });
      }
    }
  });

const file = process.argv[2] ?? 'review.yaml';
const result = schema.safeParse(parse(readFileSync(file, 'utf8')));
if (!result.success) {
  console.error(`${file} is invalid:\n${z.prettifyError(result.error)}`);
  process.exit(1);
}
const count = result.data.passes.reduce((n, pass) => n + pass.principles.length, 0);
console.log(`${file}: ${result.data.passes.length} passes, ${count} principles, ok`);
