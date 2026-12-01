import fs from 'node:fs';
import { createHash } from 'node:crypto';

const [baselineFile, literalFile, planFile, outputFile, expectedSha] = process.argv.slice(2);
const baseline = fs.readFileSync(baselineFile);
const literal = fs.readFileSync(literalFile);
const recipe = JSON.parse(fs.readFileSync(planFile, 'utf8'));
const sha = (bytes) => createHash('sha256').update(bytes).digest('hex');
if (sha(baseline) !== recipe.inputs.baseline || sha(literal) !== recipe.inputs.literal) {
  throw new Error('Input digest mismatch');
}
const segments = recipe.plan.map(([source, offset, length]) => {
  const input = source === 'baseline' ? baseline : source === 'literal' ? literal : null;
  if (!input || !Number.isSafeInteger(offset) || !Number.isSafeInteger(length) ||
      offset < 0 || length <= 0 || offset + length > input.length) {
    throw new Error('Invalid plan segment');
  }
  return input.subarray(offset, offset + length);
});
const rebuilt = Buffer.concat(segments);
if (rebuilt.length !== recipe.output.bytes ||
    recipe.output.sha256 !== expectedSha ||
    sha(rebuilt) !== expectedSha) throw new Error('Signed APK digest mismatch');
fs.writeFileSync(outputFile, rebuilt);
