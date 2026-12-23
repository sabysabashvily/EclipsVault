using System.Net;
using EclipsVault.Web.Extensions;
using Microsoft.AspNetCore.Builder;
using Microsoft.AspNetCore.Http;
using Microsoft.AspNetCore.HttpOverrides;
using Microsoft.Extensions.Configuration;
using Microsoft.Extensions.Logging.Abstractions;
using Microsoft.Extensions.Options;
using Xunit;

namespace EclipsVault.Tests.Web;

/// <summary>Runs the real forwarded-headers middleware, because its trust rules are what these settings decide.</summary>
public class TrustedProxiesTests
{
    private const string Claimed = "203.0.113.7";
    private const string Proxy = "10.0.0.2";
    private const string Stranger = "198.51.100.9";

    [Fact]
    public void A_caller_cannot_choose_its_own_address_when_no_proxy_is_configured()
    {
        var seen = Forward(Stranger);

        Assert.Equal((Stranger, "http"), seen);
    }

    [Theory]
    [InlineData("ForwardedHeaders:KnownProxies:0", Proxy)]
    [InlineData("ForwardedHeaders:KnownProxies", Proxy)]
    [InlineData("ForwardedHeaders:KnownProxies", "10.0.0.1, 10.0.0.2")]
    [InlineData("ForwardedHeaders:KnownProxies:0", "::ffff:10.0.0.2")]
    public void Only_a_listed_proxy_can_name_the_caller(string key, string value)
    {
        Assert.Equal((Claimed, "https"), Forward(Proxy, (key, value)));
        Assert.Equal((Stranger, "http"), Forward(Stranger, (key, value)));
    }

    [Theory]
    [InlineData("caddy")]
    [InlineData("10.0.0.0/24")]
    public void An_entry_that_is_not_an_address_stops_the_app_instead_of_being_ignored(string value)
    {
        var failure = Assert.Throws<InvalidOperationException>(
            () => Forward(Proxy, ("ForwardedHeaders:KnownProxies:0", value)));

        Assert.Contains("ForwardedHeaders:KnownProxies", failure.Message);
        Assert.Contains(value, failure.Message);
    }

    private static (string Address, string Scheme) Forward(string socket, params (string Key, string Value)[] settings)
    {
        var configuration = new ConfigurationBuilder()
            .AddJsonStream(new MemoryStream("""{"ForwardedHeaders":{"ForwardLimit":1,"KnownProxies":[]}}"""u8.ToArray()))
            .AddInMemoryCollection(settings.Select(s => KeyValuePair.Create(s.Key, (string?)s.Value)))
            .Build();
        var options = new ForwardedHeadersOptions();
        options.TrustConfiguredProxies(configuration);

        var context = new DefaultHttpContext();
        context.Connection.RemoteIpAddress = IPAddress.Parse(socket);
        context.Request.Scheme = "http";
        context.Request.Headers["X-Forwarded-For"] = Claimed;
        context.Request.Headers["X-Forwarded-Proto"] = "https";
        new ForwardedHeadersMiddleware(_ => Task.CompletedTask, NullLoggerFactory.Instance, Options.Create(options))
            .ApplyForwarders(context);

        return (context.Connection.RemoteIpAddress!.ToString(), context.Request.Scheme);
    }
}
