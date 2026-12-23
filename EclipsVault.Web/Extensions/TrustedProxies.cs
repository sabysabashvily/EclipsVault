using System.Net;
using EclipsVault.Core.Application.Networks;
using Microsoft.AspNetCore.HttpOverrides;

namespace EclipsVault.Web.Extensions;

/// <summary>
/// Decides whose <c>X-Forwarded-For</c> the vault believes. The sign-in throttle, the IP blacklist,
/// the trusted-network rule and the audit source address all act on the result.
/// </summary>
public static class TrustedProxies
{
    private const string Setting = "ForwardedHeaders:KnownProxies";

    public static void TrustConfiguredProxies(this ForwardedHeadersOptions options, IConfiguration configuration)
    {
        options.ForwardLimit = configuration.GetValue<int?>("ForwardedHeaders:ForwardLimit") ?? 1;
        options.KnownProxies.Clear();
        options.KnownIPNetworks.Clear();

        // A list (KnownProxies__0) or one comma-separated value (KnownProxies), which the install guide used to show.
        var section = configuration.GetSection(Setting);
        var entries = section.GetChildren().Select(child => child.Value).Append(section.Value)
            .SelectMany(value => (value ?? "").Split(',', StringSplitOptions.TrimEntries | StringSplitOptions.RemoveEmptyEntries));
        foreach (var entry in entries)
        {
            options.KnownProxies.Add(IPAddress.TryParse(entry, out var proxy)
                ? NetworkRules.Normalize(proxy)
                : throw new InvalidOperationException($"{Setting} must list IP addresses, but contains '{entry}'."));
        }

        // With both trust lists empty the middleware believes every caller, so it must read no headers at all.
        options.ForwardedHeaders = options.KnownProxies.Count == 0
            ? ForwardedHeaders.None
            : ForwardedHeaders.XForwardedFor | ForwardedHeaders.XForwardedProto;
    }
}
