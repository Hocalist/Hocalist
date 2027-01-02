import type { MetadataRoute } from 'next';
import { blogPostPath, blogPosts } from './blog/posts';
import { articleDates, blogTopicPath, groupBlogPosts } from './blog/topics';
import policies from './legal/policies.json';

const siteUrl = 'https://www.hocalist.com';

const publicRoutes = [
  '',
  '/how-it-works',
  '/pricing',
  '/safety',
  '/support',
  '/download'
];

export default function sitemap(): MetadataRoute.Sitemap {
  return [
    ...publicRoutes.map((route) => ({
      url: `${siteUrl}${route}`,
      lastModified: new Date('2026-07-09')
    })),
    { url: `${siteUrl}/about` },
    { url: `${siteUrl}/legal` },
    ...policies.map(({ path, version }) => ({
      url: siteUrl + path,
      // Policy versions may include a revision suffix, such as 2026-12-26.1.
      lastModified: new Date(version.split('.')[0])
    })),
    { url: `${siteUrl}/blog` },
    ...groupBlogPosts(blogPosts).map(({ slug }) => ({ url: siteUrl + blogTopicPath(slug) })),
    ...blogPosts.map(post => {
      const { datePublished, dateModified } = articleDates(post);
      const lastModified = dateModified ?? datePublished;
      return { url: siteUrl + blogPostPath(post.slug), ...(lastModified && { lastModified }) };
    })
  ];
}
