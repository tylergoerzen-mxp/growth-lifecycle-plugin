# Mixpanel Event Reference

Customize this file with your own event names and funnel definitions. Use `Get-Events` with a keyword search to discover additional events not listed here.

## Events by Funnel Stage

| Funnel Stage | Event Name | Description | Key Properties |
|---|---|---|---|
| Acquisition | `[your_marketing_pageview_event]` | Visitor views a marketing site page | Page URL, referrer, UTM params |
| Acquisition | `[your_signup_event]` | User creates an account | Plan type, signup method |
| Activation | `[your_data_connected_event]` | User connects a data source | Project ID, data source type |
| Activation | `[your_first_query_event]` | User runs their first query | Query type, project ID |
| Activation | `[your_activation_event]` | User hits the activation milestone | Project ID, days since signup |
| Engagement | `[your_content_viewed_event]` | User views content | Content type, project ID |
| Engagement | `[your_content_created_event]` | User creates content | Content type, project ID |
| Engagement | `[your_content_saved_event]` | User saves content | Content type, project ID |
| Retention | `[your_content_viewed_event]` | Return event for retention analysis | Same as Engagement |
| Retention | `[your_activation_event]` | Born event for retention cohort definition | Same as Activation |
| Monetization | `[your_payment_event]` | User completes a payment | Amount, plan type |
| Monetization | `[your_purchase_event]` | Self-serve plan purchase | Plan type, billing period |
| Monetization | `[your_upgrade_event]` | User upgrades their plan | From plan, to plan |
| Referral | `[your_share_event]` | User shares content | Share method, recipient type |

## Common Funnel Paths

| Funnel | Steps | Typical Use |
|---|---|---|
| Acquisition | Page View → Signup | Marketing conversion |
| Activation | Signup → Activation Reached | New user activation rate |
| Engagement | Content Created → Content Saved | Creation-to-save conversion |
| Retention | Weekly retention on Content Viewed, born on Activation | Week-over-week retention |
| Monetization | Activation Reached → Payment Made | Free-to-paid conversion |
| Referral | Activation Reached → Content Shared | Viral sharing rate |

## Notes

- Use `Get-Events` with keyword search to discover feature-specific events not listed here
- Use `Get-Property-Names` to discover available properties on any event
- Retention queries typically use a content view event as the return event and activation as the born event
