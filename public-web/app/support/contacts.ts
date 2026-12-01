import contacts from './contacts.json';

export const supportTopics = contacts.topics;

export function supportEmail(topicId: string, body?: string) {
  const topic = contacts.topics.find(({ id }) => id === topicId);
  if (!topic) throw new Error(`Unknown support topic: ${topicId}`);

  const message = body ? `&body=${encodeURIComponent(body)}` : '';
  return `mailto:${contacts.email}?subject=${encodeURIComponent(topic.subject)}${message}`;
}

export function supportAction(actionId: keyof typeof contacts.actions) {
  const { title, topic, body } = contacts.actions[actionId];
  return { title, href: supportEmail(topic, body) };
}
