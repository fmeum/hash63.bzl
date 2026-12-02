"""Checks hash63 as a dependency."""

load("@bazel_skylib//lib:unittest.bzl", "asserts", "unittest")
load("@hash63.bzl", "hash63")

def _hash63_test_impl(ctx):
    env = unittest.begin(ctx)
    asserts.equals(env, 0, hash63(""))
    asserts.equals(env, 303380576917085576, hash63("a"))
    asserts.equals(env, 4498101502862463729, hash63("//go/private:context.bzl"))
    asserts.equals(env, 4562289321820806185, hash63("\000"))
    asserts.equals(env, 6199383604279804262, hash63("\000" * 128))
    asserts.equals(env, 6594485653082487322, hash63("\000" * 129))
    asserts.equals(env, 4808697285562678414, hash63("é€😀" * 15))
    asserts.equals(env, 207888268614941612, hash63("Hello", ", world!"))
    return unittest.end(env)

hash63_test = unittest.make(_hash63_test_impl)
